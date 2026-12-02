CREATE TABLE dbo.SteamStaging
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
GO
