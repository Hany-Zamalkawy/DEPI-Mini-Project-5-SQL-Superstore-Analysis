# Retail Sales and Profitability Analysis with SQL

Mini-Project 5 analyzes the Central Superstore dataset with SQLite. The solution models the order lines as a sales fact table with customer, product, category, location, order, and shipping dimensions, then uses SQL to report sales, profitability, discount impact, shipping performance, and business recommendations.

## Repository contents

- `answer/Mini_Project_5_Script.sql` — SQLite schema, data transformation, validation queries, KPIs, and analytical queries.
- `answer/superstore.db` — prepared SQLite database used by the report.
- `answer/Schema_Diagram.png` — database relationship diagram.
- `answer/Mini_Project_5_Report.docx` — KPI report, query results, insights, and recommendations.
- `data/Central_Superstore.csv` — source dataset.
- `data/Central_Superstore.sql` — SQL-formatted source data supplied with the task.
- `docs/MINI_5_full_SQL.pdf` — assignment brief and requirements.

## Run the queries

Open `answer/superstore.db` with SQLite, then run the analytical `SELECT` statements from `answer/Mini_Project_5_Script.sql`. The script also contains the staging and dimensional-table build steps; those steps expect the source rows to be loaded into `stg_superstore` before the dimension and fact table inserts are run. The supplied database is already populated and can be used to inspect the results immediately.

Example using the SQLite shell:

```text
sqlite3 answer/superstore.db
```

Then execute individual queries from the script, or open the database in a SQLite GUI.

## Analysis highlights

The report covers the normalized star schema, key relationships, validation checks, sales and profit KPIs, state and category performance, discount bands, customer segments, shipping times, and monthly sales trends. It also summarizes five findings and three recommendations based on the query results.
