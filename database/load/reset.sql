/* ============================================================================
   Clean reset for repeating the load.
   Run this FIRST if the tables already exist (e.g., a previous load attempt),
   then re-run ../Steam_Project_Schema.sql and the numbered files.
   Junction tables drop first because of the foreign keys.
   ============================================================================ */
DROP TABLE IF EXISTS dbo.GameTags;
DROP TABLE IF EXISTS dbo.GamePublishers;
DROP TABLE IF EXISTS dbo.GameGenres;
DROP TABLE IF EXISTS dbo.Tags;
DROP TABLE IF EXISTS dbo.Publishers;
DROP TABLE IF EXISTS dbo.Genres;
DROP TABLE IF EXISTS dbo.Games;
DROP TABLE IF EXISTS dbo.SteamStaging;
GO
