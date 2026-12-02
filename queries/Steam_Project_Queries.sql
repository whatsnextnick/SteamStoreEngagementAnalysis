/* ============================================================================
   Steam Store Engagement Analysis — T-SQL Queries
   Every query is preceded by a comment stating the question it answers.

   Required coverage (majority of queries must use JOINs):
     [ ] GROUP BY + HAVING   [ ] Subqueries   [ ] CTEs   [ ] Window functions
     [ ] View: vGameEngagementMetrics  (single SELECT joining
         Games/GameGenres/Genres precomputing gap score, rating ratio, tier)
     [ ] Stored procedure: uspGameEngagementReport @AppID INT
         (gap vs threshold -> IF/ELSE 'ABANDONED' / 'HEALTHY' verdict)

   12-query plan (commit in batches of 3-4 so evolution is visible):
     1  Headline stats: total games, avg/median playtime; owners-bucket parsing
     2  Engagement-gap score per game; Top 20 abandoned       (JOIN)
     3  Avg gap by genre                                       (GROUP BY + HAVING)
     4  Price bracket vs engagement                          (JOIN + CASE)
     5  Huge ownership, near-zero median playtime              (Subquery)
     6  Rating ratio per genre w/ NULLIF divide-by-zero guard (JOIN)
     7  Engagement tiers via NTILE(4), filter abandoned tier  (CTE + window)
     8  Genre leaderboard: ROW_NUMBER vs DENSE_RANK            (window ranking)
     9  Playtime trend by year + 3-yr moving average           (window frame)
     10 Hidden gems: high rating ratio + low owners           (LEFT JOIN + IS NULL)
     11 Overhyped: high owners + mediocre ratio
     12 Stored procedure centerpiece                          (proc + IF/ELSE)
   ============================================================================ */
