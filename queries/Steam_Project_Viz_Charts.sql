-- Visualization queries: run ONE at a time (select the whole query from SELECT to ;, then run),
-- then click the Chart icon in the results grid that appears.

-- CHART 1: Average engagement gap by genre (bar chart, already sorted descending)
SELECT ge.GenreName,
       AVG(g.AveragePlaytime - g.MedianPlaytime) AS AvgGapMinutes
FROM dbo.Games AS g
JOIN dbo.GameGenres AS gg ON g.AppID = gg.AppID
JOIN dbo.Genres     AS ge ON gg.GenreID = ge.GenreID
GROUP BY ge.GenreName
HAVING COUNT(*) >= 100
ORDER BY AvgGapMinutes DESC;

-- CHART 2: Top 10 abandoned games leaderboard (horizontal bar chart)
SELECT TOP (10) Name,
       AveragePlaytime - MedianPlaytime AS GapScoreMinutes
FROM dbo.Games
ORDER BY GapScoreMinutes DESC;

-- CHART 3: Median owner playtime by release year + 3-year moving average (combo: bars + line; year is text so it sits on the axis)
SELECT CAST(YEAR(ReleaseDate) AS CHAR(4))             AS ReleaseYear,
       AVG(MedianPlaytime)                            AS AvgMedianPlaytimeMin,
       AVG(AVG(MedianPlaytime)) OVER (ORDER BY YEAR(ReleaseDate)
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS MovingAvg3YrMin
FROM dbo.Games
WHERE ReleaseDate IS NOT NULL
GROUP BY YEAR(ReleaseDate)
ORDER BY YEAR(ReleaseDate);

-- CHART 4: Genre scatter - game count vs rating ratio (each dot = one genre)
SELECT ge.GenreName,
       COUNT(*)                                            AS GameCount,
       CAST(SUM(g.PositiveRatings) * 100.0
            / NULLIF(SUM(g.PositiveRatings) + SUM(g.NegativeRatings), 0)
            AS DECIMAL(5,2))                               AS RatingRatioPct
FROM dbo.Games AS g
JOIN dbo.GameGenres AS gg ON g.AppID = gg.AppID
JOIN dbo.Genres     AS ge ON gg.GenreID = ge.GenreID
GROUP BY ge.GenreName
HAVING SUM(g.PositiveRatings) + SUM(g.NegativeRatings) >= 100000
ORDER BY GameCount DESC;
