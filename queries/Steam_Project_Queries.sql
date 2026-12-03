-- Q1: Headline catalog stats, plus parsing the owners bucket string into numeric bounds
SELECT COUNT(*)              AS TotalGames,
       AVG(AveragePlaytime)  AS CatalogAvgPlaytimeMin,
       AVG(MedianPlaytime)   AS CatalogAvgMedianMin,
       MAX(AveragePlaytime)  AS LongestAvgPlaytimeMin
FROM dbo.Games;

SELECT TOP (5) Name, Owners,
       CAST(LEFT(Owners, CHARINDEX('-', Owners) - 1) AS INT)          AS OwnersLower,
       CAST(SUBSTRING(Owners, CHARINDEX('-', Owners) + 1, 20) AS INT) AS OwnersUpper
FROM dbo.Games
ORDER BY OwnersLower DESC;
GO

-- Q2: Top 20 games with the worst engagement gap (bought but never played)
SELECT TOP (20)
       g.AppID,
       g.Name,
       STRING_AGG(ge.GenreName, ', ')       AS Genres,
       g.AveragePlaytime,
       g.MedianPlaytime,
       g.AveragePlaytime - g.MedianPlaytime AS GapScoreMinutes
FROM dbo.Games AS g
JOIN dbo.GameGenres AS gg ON g.AppID = gg.AppID
JOIN dbo.Genres     AS ge ON gg.GenreID = ge.GenreID
GROUP BY g.AppID, g.Name, g.AveragePlaytime, g.MedianPlaytime
ORDER BY GapScoreMinutes DESC;
GO

-- Q3: Which genres are impulse buys? (average engagement gap per genre)
SELECT ge.GenreName,
       COUNT(*)                                  AS GameCount,
       AVG(g.AveragePlaytime - g.MedianPlaytime) AS AvgGapMinutes,
       AVG(g.MedianPlaytime)                     AS AvgMedianPlaytimeMin
FROM dbo.Games AS g
JOIN dbo.GameGenres AS gg ON g.AppID = gg.AppID
JOIN dbo.Genres     AS ge ON gg.GenreID = ge.GenreID
GROUP BY ge.GenreName
HAVING COUNT(*) >= 100
ORDER BY AvgGapMinutes DESC;
GO

-- Q4: Do expensive games get played more? (engagement gap by price bracket)
SELECT CASE WHEN PriceGBP = 0  THEN '1. Free'
            WHEN PriceGBP < 5  THEN '2. Budget (< 5 GBP)'
            WHEN PriceGBP < 20 THEN '3. Mid (5-20 GBP)'
            WHEN PriceGBP < 60 THEN '4. Premium (20-60 GBP)'
            ELSE '5. AAA (60+ GBP)' END       AS PriceTier,
       COUNT(*)                               AS GameCount,
       AVG(AveragePlaytime - MedianPlaytime)  AS AvgGapMinutes,
       AVG(MedianPlaytime)                    AS AvgMedianPlaytimeMin
FROM dbo.Games
GROUP BY CASE WHEN PriceGBP = 0  THEN '1. Free'
              WHEN PriceGBP < 5  THEN '2. Budget (< 5 GBP)'
              WHEN PriceGBP < 20 THEN '3. Mid (5-20 GBP)'
              WHEN PriceGBP < 60 THEN '4. Premium (20-60 GBP)'
              ELSE '5. AAA (60+ GBP)' END
ORDER BY PriceTier;
GO

-- Q5: Hugely-owned games whose typical owner barely played (scalar subquery vs catalog average)
SELECT AppID, Name, Owners, MedianPlaytime, AveragePlaytime
FROM dbo.Games
WHERE MedianPlaytime <= 30
  AND CAST(LEFT(Owners, CHARINDEX('-', Owners) - 1) AS BIGINT) >
      (SELECT AVG(CAST(LEFT(Owners, CHARINDEX('-', Owners) - 1) AS BIGINT))
       FROM dbo.Games)
ORDER BY MedianPlaytime, Name;
GO

-- Q6: Which genres have the happiest owners? (rating ratio per genre, divide-by-zero guarded)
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
ORDER BY RatingRatioPct DESC;
GO

-- Q7: Which games sit in the worst engagement tier? (CTE + NTILE(4) quartiles on the gap score)
WITH GameGapTiers AS (
    SELECT AppID, Name,
           AveragePlaytime - MedianPlaytime AS GapScoreMinutes,
           NTILE(4) OVER (ORDER BY AveragePlaytime - MedianPlaytime DESC) AS GapTier
    FROM dbo.Games
    WHERE AveragePlaytime > 0
)
SELECT TOP (25) AppID, Name, GapScoreMinutes, GapTier
FROM GameGapTiers
WHERE GapTier = 1
ORDER BY GapScoreMinutes DESC;
GO

-- Q8: Genre engagement leaderboard comparing ROW_NUMBER vs RANK
SELECT ge.GenreName,
       AVG(g.AveragePlaytime - g.MedianPlaytime) AS AvgGapMinutes,
       ROW_NUMBER() OVER (ORDER BY AVG(g.AveragePlaytime - g.MedianPlaytime) DESC) AS RowNumberRank,
       RANK()       OVER (ORDER BY AVG(g.AveragePlaytime - g.MedianPlaytime) DESC) AS GapRank
FROM dbo.Games AS g
JOIN dbo.GameGenres AS gg ON g.AppID = gg.AppID
JOIN dbo.Genres     AS ge ON gg.GenreID = ge.GenreID
GROUP BY ge.GenreName
ORDER BY AvgGapMinutes DESC;
GO


-- Q9: Typical owner playtime by release year with a 3-year moving average

SELECT YEAR(ReleaseDate) AS ReleaseYear,
    AVG(MedianPlaytime) AS AvgMedianPlaytimeMin,
    AVG(AVG(MedianPlaytime)) OVER (ORDER BY YEAR(ReleaseDate)
    ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS MovingAvg3YrMin
FROM dbo.Games
WHERE ReleaseDate IS NOT NULL
GROUP BY YEAR(ReleaseDate)
ORDER BY ReleaseYear;
GO

-- View: vGameEngagementMetrics precomputes gap score, rating ratio, and parsed owners bound (reused by Q10-Q12)
DROP VIEW IF EXISTS dbo.vGameEngagementMetrics;
GO
CREATE VIEW dbo.vGameEngagementMetrics
AS
SELECT 
    g.AppID,
    g.Name,
    ge.GenreName,
    YEAR(g.ReleaseDate)  AS ReleaseYear,
    g.PriceGBP,
    g.AveragePlaytime,
    g.MedianPlaytime,
    g.AveragePlaytime - g.MedianPlaytime AS GapScoreMinutes,
    g.PositiveRatings,
    g.NegativeRatings,
    g.PositiveRatings + g.NegativeRatings AS TotalRatings,
    CAST(g.PositiveRatings * 100.0
    / NULLIF(g.PositiveRatings + g.NegativeRatings, 0) AS DECIMAL(5,2)) AS RatingRatioPct,
    g.Owners,
    CAST(LEFT(g.Owners, CHARINDEX('-', g.Owners) - 1) AS INT) AS OwnersLower
FROM dbo.Games AS g
LEFT JOIN dbo.GameGenres AS gg ON g.AppID = gg.AppID
LEFT JOIN dbo.Genres   AS ge ON gg.GenreID = ge.GenreID;
GO

-- Q10: Hidden gems - highly rated games that never got popular (anti-join against the 500k+ owners club)
SELECT g.AppID, g.Name, g.GenreName, g.RatingRatioPct, g.TotalRatings, g.Owners
FROM dbo.vGameEngagementMetrics AS g
LEFT JOIN (SELECT AppID
    FROM dbo.vGameEngagementMetrics
    WHERE OwnersLower >= 500000) AS PopularClub
    ON g.AppID = PopularClub.AppID
WHERE PopularClub.AppID IS NULL
  AND g.RatingRatioPct >= 90
  AND g.TotalRatings   >= 100
ORDER BY g.RatingRatioPct DESC, g.TotalRatings DESC;
GO

-- Q11: Overhyped - massive ownership but mediocre ratings
SELECT AppID, Name, GenreName, Owners, OwnersLower,
    RatingRatioPct, MedianPlaytime, GapScoreMinutes
FROM dbo.vGameEngagementMetrics
WHERE OwnersLower  >= 1000000
  AND RatingRatioPct < 70
ORDER BY OwnersLower DESC, RatingRatioPct;
GO

-- Q12: Stored procedure giving an engagement verdict for any game (IF/ELSE)
DROP PROCEDURE IF EXISTS dbo.uspGameEngagementReport;
GO
CREATE PROCEDURE dbo.uspGameEngagementReport
    @AppID INT
AS
BEGIN
    DECLARE @Name NVARCHAR(300), @Gap INT, @AvgGap INT;

    SELECT @Name = Name, @Gap = AveragePlaytime - MedianPlaytime
    FROM dbo.Games
    WHERE AppID = @AppID;

    SELECT @AvgGap = AVG(AveragePlaytime - MedianPlaytime)
    FROM dbo.Games;

    IF @Gap > @AvgGap
        SELECT @Name AS Game, @Gap AS GapMinutes, @AvgGap AS CatalogAvgGapMinutes,
               'ABANDONED: bought but not played' AS Verdict;
    ELSE
        SELECT @Name AS Game, @Gap AS GapMinutes, @AvgGap AS CatalogAvgGapMinutes,
               'HEALTHY: typical owner actually plays it' AS Verdict;
END
GO

EXEC dbo.uspGameEngagementReport @AppID = 730;
EXEC dbo.uspGameEngagementReport @AppID = 275850;
GO