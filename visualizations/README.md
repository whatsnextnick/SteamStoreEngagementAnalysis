# Visualizations

Four charts built in DBCode from the queries in [`queries/Steam_Project_Viz_Charts.sql`](../queries/Steam_Project_Viz_Charts.sql).

## Chart 1 — Average Engagement Gap by Genre

Which genres are bought but not played? Massively Multiplayer towers over the catalog; genres at the tail go negative, meaning the typical owner actually plays more than the average suggests.

![Average engagement gap by genre](Chart1.png)

## Chart 2 — Top 10 Abandoned Games

The specific games with the worst gap between ownership and playtime — dominated by huge, heavily-owned titles.

![Top 10 abandoned games](Chart2.png)

## Chart 3 — Median Owner Playtime by Release Year + 3-Year Moving Average

Typical owner playtime peaked with 2013-era releases and has declined since as the catalog flooded.

![Playtime by release year with moving average](Chart3.png)

## Chart 4 — Game Count vs Rating Ratio by Genre

Each dot is one genre: bigger genres are not rated worse — size and owner happiness are not tied.

![Genre scatter: game count vs rating ratio](Chart4.png)
