"""Steam Store Engagement Analysis - data wrangling script.

Reads the raw Kaggle CSVs, splits the comma-separated fields (genres,
publishers), reshapes the wide steamspy tag table to long format, and emits
batched .sql INSERT files into database/load/. Run the emitted files in
VS Code against SteamStoreDB in numeric order (01 before 03, etc.).

Inputs  : data/steam.csv, data/steamspy_tag_data.csv  (raw CSVs are gitignored)
Outputs : database/load/*.sql

Design notes:
- Genres/Publishers/Tags are emitted with SET IDENTITY_INSERT and deterministic
  IDs, so the junction-table files can reference literal lookup IDs.
- Single quotes are escaped by doubling (''); empty strings become NULL
  (or 0 for numeric NOT NULL columns); owners stays raw ('20000-50000').
- Games with no genre/publisher simply get no junction row (LEFT JOIN later).
- Stdlib only - no pip install needed.
"""

import csv
import os
import unicodedata
from datetime import datetime

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(BASE_DIR, "data")
LOAD_DIR = os.path.join(BASE_DIR, "database", "load")

STEAM_CSV = os.path.join(DATA_DIR, "steam.csv")
TAGS_CSV = os.path.join(DATA_DIR, "steamspy_tag_data.csv")

ROWS_PER_BATCH = 500  # rows per INSERT .. VALUES group; each group ends with GO

GAMES_COLS = ("(AppID, Name, ReleaseDate, IsEnglish, RequiredAge, Platforms, "
              "Achievements, PositiveRatings, NegativeRatings, AveragePlaytime, "
              "MedianPlaytime, Owners, PriceGBP)")

STAGING_DDL = """CREATE TABLE dbo.SteamStaging
(
    AppID NVARCHAR(50) NULL,
    Name NVARCHAR(500) NULL,
    ReleaseDate NVARCHAR(50) NULL,
    English NVARCHAR(10) NULL,
    Developer NVARCHAR(1000) NULL,
    Publisher NVARCHAR(1000) NULL,
    Platforms NVARCHAR(200) NULL,
    RequiredAge NVARCHAR(20) NULL,
    Categories NVARCHAR(MAX) NULL,
    Genres NVARCHAR(2000) NULL,
    SteamSpyTags NVARCHAR(MAX) NULL,
    Achievements NVARCHAR(20) NULL,
    PositiveRatings NVARCHAR(20) NULL,
    NegativeRatings NVARCHAR(20) NULL,
    AveragePlaytime NVARCHAR(20) NULL,
    MedianPlaytime NVARCHAR(20) NULL,
    Owners NVARCHAR(50) NULL,
    Price NVARCHAR(20) NULL
);
GO"""


# --------------------------------------------------------------------------
# SQL literal helpers
# --------------------------------------------------------------------------
def qtext(value):
    """Single-quoted, escaped NVARCHAR literal; '' or None -> NULL.

    Runs through clean_name() so invisible characters can't leak into
    stored values (they break GROUP BY/visualizations even without a
    unique constraint).
    """
    if value is None:
        return "NULL"
    value = clean_name(value)
    if value == "":
        return "NULL"
    return "N'" + value.replace("'", "''") + "'"


def qint(value):
    if value is None:
        return "0"
    value = value.strip()
    return value if value.lstrip("-").isdigit() else "0"


def qdecimal(value):
    if value is None:
        return "0"
    value = value.strip()
    try:
        return "%.2f" % float(value)
    except ValueError:
        return "0"


def qdate(value):
    """MM/DD/YYYY -> 'YYYY-MM-DD'; anything unparseable -> NULL."""
    if value is None:
        return "NULL"
    value = value.strip()
    for fmt in ("%m/%d/%Y", "%Y-%m-%d", "%d %b %Y", "%b %d, %Y"):
        try:
            return "'%s'" % datetime.strptime(value, fmt).strftime("%Y-%m-%d")
        except ValueError:
            continue
    return "NULL"


def qbit(value):
    return "1" if (value or "").strip() not in ("", "0") else "0"


def split_list(value):
    """Split a comma- or semicolon-separated cell into a clean list.

    steam.csv is inconsistent: most rows separate genres/publishers with
    commas, but some rows (mainly non-game software) use semicolons.
    """
    if not value:
        return []
    parts = value.replace(";", ",").split(",")
    return [part.strip() for part in parts if part.strip()]


def clean_name(value):
    """Normalize a name for dedup + storage.

    The CSV contains invisible Unicode characters (bidi control marks, zero
    width spaces - category Cf) that make visually identical names distinct
    strings, plus non-ASCII spaces (NBSP, ideographic space). Drop the
    invisible chars, convert odd spaces to regular ones, and trim.
    """
    value = value.replace("\u00a0", " ").replace("\u3000", " ")
    return "".join(ch for ch in value
                   if unicodedata.category(ch) != "Cf").strip()


class Lookup:
    """Deduplicated name -> ID map.

    Keys are case-insensitive (name.casefold()) because the UNIQUE constraint
    on the SQL side uses the database's case-insensitive collation
    ('Fire hose Games' == 'Fire Hose Games'); names are normalized with
    clean_name() first so invisible characters can't split duplicates.
    The first-seen casing wins. IDs are 1-based in first-seen order so
    emitted files are deterministic.
    """
    def __init__(self):
        self.ids = {}     # normalized casefolded name -> id
        self.names = {}   # id -> original (first-seen, cleaned) name

    def add(self, name):
        name = clean_name(name)
        key = name.casefold()
        if key not in self.ids:
            self.ids[key] = len(self.ids) + 1
            self.names[len(self.ids)] = name
        return self.ids[key]

    def get(self, name):
        return self.ids[clean_name(name).casefold()]

    def __len__(self):
        return len(self.ids)


# --------------------------------------------------------------------------
# File writers
# --------------------------------------------------------------------------
def write_file(filename, text):
    os.makedirs(LOAD_DIR, exist_ok=True)
    path = os.path.join(LOAD_DIR, filename)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    size_kb = os.path.getsize(path) / 1024
    print("  wrote %-28s %8.1f KB" % (os.path.join("database", "load", filename), size_kb))


def batched_insert(table, cols, tuples):
    """Many INSERT .. VALUES statements, ROWS_PER_BATCH rows each, GO after each."""
    chunks = []
    for i in range(0, len(tuples), ROWS_PER_BATCH):
        group = tuples[i:i + ROWS_PER_BATCH]
        chunks.append("INSERT INTO dbo.%s %s\nVALUES\n%s;\nGO"
                      % (table, cols, ",\n".join(group)))
    return "\n\n".join(chunks) + "\n"


def lookup_file(table, id_col, name_col, lookup):
    """IDENTITY_INSERT-wrapped inserts so junction files can use literal IDs."""
    lines = ["SET IDENTITY_INSERT dbo.%s ON;" % table, ""]
    tuples = ["(%d, %s)" % (idx, qtext(lookup.names[idx]))
              for idx in sorted(lookup.names)]
    for i in range(0, len(tuples), ROWS_PER_BATCH):
        group = tuples[i:i + ROWS_PER_BATCH]
        lines.append("INSERT INTO dbo.%s (%s, %s)\nVALUES\n%s;"
                     % (table, id_col, name_col, ",\n".join(group)))
        lines.append("")
    lines.append("SET IDENTITY_INSERT dbo.%s OFF;" % table)
    lines.append("GO")
    return "\n".join(lines) + "\n"


def games_row(r):
    return "(%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)" % (
        qint(r["appid"]), qtext(r["name"]), qdate(r["release_date"]),
        qbit(r["english"]), qint(r["required_age"]), qtext(r["platforms"]),
        qint(r["achievements"]), qint(r["positive_ratings"]),
        qint(r["negative_ratings"]), qint(r["average_playtime"]),
        qint(r["median_playtime"]), qtext(r["owners"]), qdecimal(r["price"]))


# --------------------------------------------------------------------------
# Main
# --------------------------------------------------------------------------
def main():
    for path in (STEAM_CSV, TAGS_CSV):
        if not os.path.exists(path):
            raise SystemExit(
                "Missing %s\nDownload both CSVs from "
                "https://www.kaggle.com/datasets/nikdavis/steam-store-games "
                "into the data/ folder (see database/load/README.md)." % path)

    write_file("00_staging_table.sql", STAGING_DDL + "\n")

    # ---- steam.csv -------------------------------------------------------
    genres = Lookup()      # GenreName -> deterministic GenreID
    publishers = Lookup()  # PublisherName -> deterministic PublisherID
    games_tuples = []
    game_genres = set()
    game_pubs = set()
    seen_appids = set()
    games_with_genre = set()
    games_with_pub = set()
    skipped = duplicates = 0

    with open(STEAM_CSV, newline="", encoding="utf-8-sig") as f:
        for r in csv.DictReader(f):
            appid_raw = (r.get("appid") or "").strip()
            if not appid_raw.isdigit():
                skipped += 1
                continue
            appid = int(appid_raw)
            if appid in seen_appids:
                duplicates += 1
                continue
            seen_appids.add(appid)

            games_tuples.append(games_row(r))

            for name in split_list(r.get("genres")):
                game_genres.add((appid, genres.add(name)))
                games_with_genre.add(appid)

            for name in split_list(r.get("publisher")):
                game_pubs.add((appid, publishers.add(name)))
                games_with_pub.add(appid)

    write_file("01_games.sql", batched_insert("Games", GAMES_COLS, games_tuples))
    write_file("02_genres.sql", lookup_file("Genres", "GenreID", "GenreName", genres))
    write_file("03_game_genres.sql",
               batched_insert("GameGenres", "(AppID, GenreID)",
                              ["(%d, %d)" % t for t in sorted(game_genres)]))
    write_file("04_publishers.sql",
               lookup_file("Publishers", "PublisherID", "PublisherName", publishers))
    write_file("05_game_publishers.sql",
               batched_insert("GamePublishers", "(AppID, PublisherID)",
                              ["(%d, %d)" % t for t in sorted(game_pubs)]))

    # ---- steamspy_tag_data.csv -------------------------------------------
    with open(TAGS_CSV, newline="", encoding="utf-8-sig") as f:
        reader = csv.reader(f)
        header = next(reader)
        tag_names = header[1:]
        tags = Lookup()
        for name in tag_names:
            tags.add(name)
        game_tags = set()
        for row in reader:
            if not row or not row[0].strip().isdigit():
                continue
            appid = int(row[0].strip())
            if appid not in seen_appids:
                continue  # tag data for a game missing from steam.csv
            for i, count in enumerate(row[1:]):
                count = count.strip()
                if count.isdigit() and int(count) > 0:
                    game_tags.add((appid, tags.get(tag_names[i]), int(count)))

    write_file("06_tags.sql", lookup_file("Tags", "TagID", "TagName", tags))
    write_file("07_game_tags.sql",
               batched_insert("GameTags", "(AppID, TagID, TagCount)",
                              ["(%d, %d, %d)" % t for t in sorted(game_tags)]))

    # ---- sanity summary ---------------------------------------------------
    n_games = len(games_tuples)
    print()
    print("steam.csv: %s games (%d skipped, %d duplicate AppIDs)"
          % ("{:,}".format(n_games), skipped, duplicates))
    print("  genres:    %5d unique  -> %s GameGenres rows"
          % (len(genres), "{:,}".format(len(game_genres))))
    print("  publishers:%5d unique  -> %s GamePublishers rows"
          % (len(publishers), "{:,}".format(len(game_pubs))))
    print("  games without genre:    %s (%.1f%%)"
          % ("{:,}".format(n_games - len(games_with_genre)),
             100.0 * (n_games - len(games_with_genre)) / n_games))
    print("  games without publisher:%s (%.1f%%)"
          % ("{:,}".format(n_games - len(games_with_pub)),
             100.0 * (n_games - len(games_with_pub)) / n_games))
    print("steamspy_tag_data.csv: %d tags -> %s GameTags rows (non-zero counts)"
          % (len(tags), "{:,}".format(len(game_tags))))
    print()
    print("Next: run database/Steam_Project_Schema.sql first, then the files")
    print("above in numeric order in VS Code against SteamStoreDB.")


if __name__ == "__main__":
    main()
