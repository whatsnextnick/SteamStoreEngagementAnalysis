/* ============================================================================
   STEAM STORE ENGAGEMENT ANALYSIS - SCHEMA (DDL)
   Final Project - Azure SQL Database
   Source: https://www.kaggle.com/datasets/nikdavis/steam-store-games
           (steam.csv ~27,000 games; steamspy_tag_data.csv)
   ----------------------------------------------------------------------------
   DESIGN NOTES:
     - steam.csv stores genres, developers, publishers as COMMA-SEPARATED
       strings in single cells. We normalize them into lookup tables +
       cross-reference (junction) tables - the same pattern as
       AdventureWorks (e.g., Purchasing.ProductVendor).
     - This yields 7 tables with real JOIN paths for the analysis queries.
     - steamspy_tag_data.csv is extremely wide (one column per tag); we
       reshape it into a long-format GameTags table (AppID, TagID, TagCount).
   ============================================================================ */

/* --------------------------------------------------------------------------
   1) Games - the core fact table (one row per game, from steam.csv)
   -------------------------------------------------------------------------- */
CREATE TABLE dbo.Games
(
    AppID            INT           NOT NULL PRIMARY KEY,   -- appid in the CSV
    Name             NVARCHAR(300) NOT NULL,
    ReleaseDate      DATE          NULL,                   -- release_date (MM/DD/YYYY -> DATE)
    IsEnglish        BIT           NOT NULL DEFAULT 1,     -- english (0/1)
    RequiredAge      INT           NOT NULL DEFAULT 0,     -- required_age
    Platforms        NVARCHAR(50)  NULL,                   -- e.g. 'windows;mac;linux' (kept raw)
    Achievements     INT           NOT NULL DEFAULT 0,
    PositiveRatings  INT           NOT NULL DEFAULT 0,
    NegativeRatings  INT           NOT NULL DEFAULT 0,
    AveragePlaytime  INT           NOT NULL DEFAULT 0,     -- minutes (SteamSpy estimate)
    MedianPlaytime   INT           NOT NULL DEFAULT 0,     -- minutes (SteamSpy estimate)
    Owners           NVARCHAR(20)  NULL,                   -- BUCKET text, e.g. '20000-50000'
    PriceGBP         DECIMAL(10,2) NOT NULL DEFAULT 0      -- price column is GBP in this dataset
);
GO

/* --------------------------------------------------------------------------
   2) Genres lookup + 3) GameGenres junction (Game <-> Genre, many-to-many)
   -------------------------------------------------------------------------- */
CREATE TABLE dbo.Genres
(
    GenreID   INT          IDENTITY(1,1) NOT NULL PRIMARY KEY,
    GenreName NVARCHAR(100) NOT NULL UNIQUE
);
GO

CREATE TABLE dbo.GameGenres
(
    AppID   INT NOT NULL REFERENCES dbo.Games (AppID),
    GenreID INT NOT NULL REFERENCES dbo.Genres (GenreID),
    CONSTRAINT PK_GameGenres PRIMARY KEY (AppID, GenreID)   -- composite PK, the junction pattern
);
GO

/* --------------------------------------------------------------------------
   4) Publishers lookup + 5) GamePublishers junction
   -------------------------------------------------------------------------- */
CREATE TABLE dbo.Publishers
(
    PublisherID   INT           IDENTITY(1,1) NOT NULL PRIMARY KEY,
    PublisherName NVARCHAR(300) NOT NULL UNIQUE
);
GO

CREATE TABLE dbo.GamePublishers
(
    AppID       INT NOT NULL REFERENCES dbo.Games (AppID),
    PublisherID INT NOT NULL REFERENCES dbo.Publishers (PublisherID),
    CONSTRAINT PK_GamePublishers PRIMARY KEY (AppID, PublisherID)
);
GO

/* --------------------------------------------------------------------------
   6) Tags lookup + 7) GameTags junction (from steamspy_tag_data.csv,
      reshaped long: one row per game/tag with the tag's vote count)
   -------------------------------------------------------------------------- */
CREATE TABLE dbo.Tags
(
    TagID   INT          IDENTITY(1,1) NOT NULL PRIMARY KEY,
    TagName NVARCHAR(100) NOT NULL UNIQUE
);
GO

CREATE TABLE dbo.GameTags
(
    AppID    INT NOT NULL REFERENCES dbo.Games (AppID),
    TagID    INT NOT NULL REFERENCES dbo.Tags (TagID),
    TagCount INT NOT NULL DEFAULT 0,
    CONSTRAINT PK_GameTags PRIMARY KEY (AppID, TagID)
);
GO

/* --------------------------------------------------------------------------
   HELPER INDEXES - every junction FK gets an index so the JOINs SEEK
   instead of scan (also a good talking point for the presentation)
   -------------------------------------------------------------------------- */
CREATE INDEX IX_GameGenres_GenreID  ON dbo.GameGenres  (GenreID);
CREATE INDEX IX_GamePublishers_Pub  ON dbo.GamePublishers (PublisherID);
CREATE INDEX IX_GameTags_TagID      ON dbo.GameTags (TagID);
GO

/* ============================================================================
   DATA WRANGLING PLAN (read before loading!)
   ----------------------------------------------------------------------------
   steam.csv CANNOT be loaded directly into this schema - genres/publishers
   are comma-separated inside single cells. Two supported routes:

   ROUTE A (recommended - your instructor explicitly suggests Gen AI):
     1. Load steam.csv into a staging table (single NVARCHAR(MAX) columns or
        all columns as text) via Azure portal "Upload CSV" / BULK INSERT.
     2. Use a Gen AI-generated PYTHON script to read the CSV, split the
        'genres' and 'publisher' columns on commas, and emit:
          - INSERT INTO Games (...) VALUES (...);           (from steam.csv rows)
          - INSERT INTO Genres/Publishers + junction rows   (deduplicated lists)
        Run the script locally to produce .sql files, then run those in
        VS Code against Azure. 27k rows -> a few batched INSERT files.
     3. Reshape steamspy_tag_data.csv the same way into GameTags/Tags.

   ROUTE B (pure T-SQL, using built-in STRING_SPLIT - NOT a course topic,
   so treat it as optional):
        INSERT INTO dbo.Genres (GenreName)
        SELECT DISTINCT VALUE FROM dbo.SteamStaging
        CROSS APPLY STRING_SPLIT(Genres, ',');
        -- then a join-back to populate GameGenres.

   DATA GOTCHAS to document in your README (evidence of wrangling = points):
     - owners is a RANGE string ('20000-50000') -> OwnersLower/OwnersUpper
       can be parsed later with string functions (LEFT/SUBSTRING/CHARINDEX)
     - price is in GBP, not USD
     - release_date is MM/DD/YYYY
     - some rows have no genres or publisher -> junction rows simply absent
       (LEFT JOIN in queries, never INNER, when you need "all games")
   ============================================================================ */

/* --------------------------------------------------------------------------
   POST-LOAD SANITY CHECKS (run these and keep the output for the README)
   -------------------------------------------------------------------------- */
SELECT COUNT(*) AS GameCount       FROM dbo.Games;         -- expect ~27,000
SELECT COUNT(*) AS GenreCount      FROM dbo.Genres;
SELECT COUNT(*) AS GameGenreRows   FROM dbo.GameGenres;    -- > GameCount (games w/ 2+ genres)
SELECT COUNT(*) AS PublisherCount  FROM dbo.Publishers;
SELECT COUNT(*) AS TagCount        FROM dbo.Tags;
SELECT COUNT(*) AS GameTagRows     FROM dbo.GameTags;

-- games with no genre row. Expect 0: with genre cells split on BOTH ',' and
-- ';' every game gets at least one genre. A non-zero count would mean genre
-- rows were lost during load.
SELECT COUNT(*) AS GamesWithoutGenre
FROM dbo.Games g
LEFT JOIN dbo.GameGenres gg ON g.AppID = gg.AppID
WHERE gg.AppID IS NULL;

-- games with no publisher row. Expect 6 — this is the LEFT JOIN rationale:
-- optional relationships are queried defensively even when coverage is high.
SELECT COUNT(*) AS GamesWithoutPublisher
FROM dbo.Games g
LEFT JOIN dbo.GamePublishers gp ON g.AppID = gp.AppID
WHERE gp.AppID IS NULL;
GO