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
