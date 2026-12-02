# Setting Up the SteamStoreDB Database in Azure

Adapted from the course guide *"Importing the AdventureWorks OLTP Database into Azure."*

**Key difference:** AdventureWorks arrives as a `.bacpac` backup file that Azure imports for you. This project's database is **created empty** and built from our own SQL files — the schema in `Steam_Project_Schema.sql`, then data loaded from the Kaggle CSVs. There is **no storage account and no .bacpac** — those sections of the original guide are skipped entirely.

## Introduction

Follow the steps in this guide to create the Steam Store engagement database in your Azure account. Because the database starts empty and we control what goes into it, it stays small (well under 5 GB), and the compute settings below keep billing to a few cents of student credit per month.

## Creating the Database

Make sure you are logged into the Azure Portal with your student account: https://portal.azure.com/
In the search bar at the top of the Azure window, type **SQL logical servers**
Choose the **SQL server** option (not the database option)
In the result list, click the name of the server you created in the first exercise.
Click the **Create database** button in the toolbar at the top.
You may have to click the … button at the right to see additional options.
Basics tab:
Subscription: Make sure **Azure for Students** is selected.
Resource group: It should display the one you created in the first exercise.
Database name: **SteamStoreDB**
Server: should already show your server — leave it.
Click the **Review + create** button at the bottom.
Review the summary and click **Create** when ready.
Wait for the deployment to finish. It may take a few minutes.
You are done when the message reads "Your deployment is complete"
Under the Next Steps section, click the **Go to resource** button.

## Configuring Compute + Storage (keeps costs minimal)

Same cost-saving settings as the course guide:
Click the **Settings** option in the left menu, then **Compute + storage**. Settings to change:
Compute Tier: **Serverless**
Max vCores: **1**
Auto-pause delay: **Enable; Days: 0; Hours: 0; Minutes: 15**
Data max size: **5 GB**
Backup storage redundancy: **Locally-redundant backup storage**
Click the **Apply** button.

> **Note:** in regions that support Availability Zones, LRS is grayed out and only the zone-redundant options (ZRS / GZRS) are offered for new databases. That is expected — choose **Zone-redundant (ZRS)**. At this database size the cost difference from LRS is negligible, so no course or budget requirement is affected.

## Allowing Your Machine to Connect (firewall rule)

The original guide stops before this because it ends at the import. We connect from VS Code on our own machines, so Azure must allow your IP address:
In the search bar, type **SQL logical servers** and open your server (one level above the database).
Click **Networking** in the left menu under Security.
Click **Add your client IPv4 address** (Azure fills in your current IP), then click **Save**.

## Creating the Schema and Loading the Data

This section replaces the entire "Importing the Database" and "Deleting the Database Backup File" sections of the original guide.

1. Open **VS Code** with the **MS SQL extension**. Connect with: Server = `<your-server>.database.windows.net`, Authentication = SQL Login, the admin login/password from the first exercise, Database = `SteamStoreDB`.
2. Run `database/Steam_Project_Schema.sql` (highlight + F5, one `GO` batch at a time). This creates the 7 tables and the junction-table indexes.
3. Download `steam.csv` and `steamspy_tag_data.csv` from https://www.kaggle.com/datasets/nikdavis/steam-store-games and place them in the `data/` folder (gitignored — raw data is not committed).
4. Run `data_wrangling/wrangle_steam_data.py` (Gen AI-assisted) to generate the batched INSERT files into `database/load/`.
5. Run the generated `.sql` files in VS Code against `SteamStoreDB`, one `GO` batch at a time. Load order: Games → Genres/GameGenres → Publishers/GamePublishers → Tags/GameTags.
6. Run the sanity-check queries at the end of `Steam_Project_Schema.sql` and keep the output for the README/commit history: expect ~27,000 rows in `Games`, more rows in `GameGenres` than `Games` (multi-genre games), and a small percentage of games with no genre row (which is why the analysis queries use LEFT JOINs, never INNER, when "all games" are needed).

## What Changed from the Original Guide

| Original guide (AdventureWorks) | This project |
|---|---|
| Create storage account + container, upload .bacpac | Skipped — no backup file exists |
| Import database from the .bacpac | Create an empty database named `SteamStoreDB` |
| Delete the .bacpac when done | Nothing to delete |
| Stop before connecting | Firewall rule, then schema + data load from the repo's SQL files |

## Troubleshooting: "Resource was disallowed by Azure ... best available regions"

Azure for Students subscriptions carry a policy that limits deployments to a small allow-list of regions. The list is **per-subscription and changes over time** — do not trust generic region lists from the web.

**Fastest fix — reuse the existing server:** create the database on the SQL server you already set up in exercise 1, instead of creating a new server/resource group. That server already lives in an allowed region, and creating a database on an existing server never asks for a region: SQL logical servers → your server → **Create database** → name it `SteamStoreDB` → Review + create. Reuse the existing resource group too.

**To see your exact allowed regions:** Portal → **Subscriptions** → your subscription → **Policy** → **Assignments** → open the *"Allowed resource deployment regions"* assignment → **Parameters** shows the allowed list.

**Cleanup after failed attempts:** check the portal for half-created resources and delete any empty or broken resource groups/deployments so nothing lingers in your subscription.

