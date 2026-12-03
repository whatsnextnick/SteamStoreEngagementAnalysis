# Steam Store Engagement Analysis

## Team

| Name |
|---|
| Nicholas Monplaisir |
| Bido Horiuchi |
| Marc Anthony |

## Topic and thesis: 
Most games are bought and abandoned and the gap between the sales of a game and how much its played corresponds with how engaging a game truly is, or on the other hand how well marketed the game is. 

## Goals 

1. Measure how large the ownership playback gap across the catalog?
2. Explain which genres, price brackets, and release eras show the worst gaps?
3. Find the exceptions which have high ratings + low ownership
4. Find the games which are overhyped with massive ownership + mediocre ratings
5. Build a reusable verdict** — a stored procedure classifying any game + a view showcasing some engagement metrics

## Database

- **Name:** (SteamStoreDB)
- **Link:** (cap2761c-monplaisir-1.database.windows.net)
- **Source:** [Steam Store Games — Kaggle](https://www.kaggle.com/datasets/nikdavis/steam-store-games) (`steam.csv`, `steamspy_tag_data.csv`)
- **Schema:** 7 tables — `Games`, `Genres`, `GameGenres`, `Publishers`, `GamePublishers`, `Tags`, `GameTags` (see [`database/`](database/))

## Visualizations

All four charts live in [`visualizations/`](visualizations/), built in DBCode from the queries in [`queries/Steam_Project_Viz_Charts.sql`](queries/Steam_Project_Viz_Charts.sql).

**Where the gap lives — average engagement gap by genre:**

![Average engagement gap by genre](visualizations/Chart1.png)

**The worst offenders — top 10 bought-but-abandoned games:**

![Top 10 abandoned games](visualizations/Chart2.png)

## AI Usage

- Data wrangling

## Known Limitations 

The time/ownership are SteamSpy estimates (anchor on the gap, not absolutes), data ends 2019, price is GBP.