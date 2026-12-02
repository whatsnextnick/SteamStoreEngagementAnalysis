# Steam Store Engagement Analysis

## Team

| Name | GitHub |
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
- **Link:** (Azure portal / connection info — TBD)
- **Source:** [Steam Store Games — Kaggle](https://www.kaggle.com/datasets/nikdavis/steam-store-games) (`steam.csv`, `steamspy_tag_data.csv`)
- **Schema:** 7 tables — `Games`, `Genres`, `GameGenres`, `Publishers`, `GamePublishers`, `Tags`, `GameTags` (see [`database/`](database/))
