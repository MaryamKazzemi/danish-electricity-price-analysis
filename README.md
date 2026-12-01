# Why do Danish electricity prices change so much?

A SQL analysis of the wholesale (day-ahead) electricity price in Denmark, price areas
**DK1** (west) and **DK2** (east), from 1 November 2025 to 30 October 2026.

Everything is done in SQL (MySQL): loading the data, checking its quality, analysing it and
answering the questions.

## Questions

1. What is the average price in DK1 and DK2, and which is more expensive?
2. Which hours of the day are cheapest and most expensive?
3. Which months are cheaper or more expensive?
4. How often are prices negative, and when?
5. How are wind production and price related?

## Main findings

All prices below are in Danish kroner (DKK) per MWh.

**1. Power costs a bit more in the east.**
DK2 averaged 819 and DK1 averaged 805. That is a difference of less than 2%.

**2. Midday is cheap, the evening is expensive.**
Prices are lowest around 13:00 and highest around 19:00-20:00, when power costs about
2.5 times as much. The difference is much bigger in summer.

**3. Some months cost much more than others.**
December 2025 and April 2026 were the cheapest months. October 2026 was the most expensive,
at almost twice the December price. With only one year of data, I can't tell whether this
happens every year.

**4. Prices sometimes drop below zero.**
This is rare: 2.4% of the time in DK1 and 1.1% in DK2. It only happened from March to
October, mostly in the middle of the day. In DK1 it was far more common at weekends than
on workdays.

**5. Windy hours are cheaper.**
In the windiest hours (the top fifth), power was about one third cheaper than in the calmest
hours. The link still holds when I compare the same time of day within the same month
(correlation -0.47 in DK1 and -0.50 in DK2). But wind doesn't explain everything, such as
why some months are expensive or why prices change during the day.

### Other things I noticed

- **Some wind data was wrong.** I compared two sources and found that the main one seems to
  count wind power twice on 27-29 October 2026 (plus one hour on 30 October). I marked these
  72 hours in each area and left them out of the wind analysis, without deleting them.
- **One price stands out.** On 17 February 2026, DK2 had a price far above all the
  neighbouring areas. I kept it in the data.
- **Price can affect production too.** When prices fell below -20, large offshore wind farms
  produced much less than usual, and so did large solar plants in DK1. Small solar did not.
  It looks like some large plants turn down their production when prices are negative.

## Data

| Table | One row | Rows | Dataset |
|---|---|---|---|
| `day_ahead_prices` | one area, 15 minutes (DK1, DK2, DE, NO2, SE3, SE4) | 209,664 | [DayAheadPrices](https://www.energidataservice.dk/tso-electricity/DayAheadPrices) |
| `wind_hourly` | one area, one hour (DK1, DK2) | 17,472 | [ProductionConsumptionSettlement](https://www.energidataservice.dk/tso-electricity/ProductionConsumptionSettlement) |
| `wind_check_hourly` | one area, one hour (DK1, DK2), selected columns | 17,472 | [GenerationProdTypeExchange](https://www.energidataservice.dk/tso-electricity/GenerationProdTypeExchange) |

The wind data comes from [Energi Data Service](https://www.energidataservice.dk) (datasets `ProductionConsumptionSettlement` and `GenerationProdTypeExchange`).

The main analysis uses one wind dataset. A second dataset is used only to check its quality. The faulty hours had little effect on the main results.

Source of all data: Energinet (www.energidataservice.dk), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The CSV files in `data/` are exports
from the MySQL tables used in this project.

## SQL techniques used

- Loading data: `CREATE TABLE`, `LOAD DATA`, primary keys
- Data quality: missing values, duplicates, completeness, daylight-saving days, cross-checking two sources
- Common table expressions (`WITH`) and views
- Window functions: `ROW_NUMBER`, `RANK`, `NTILE`, `LAG`, `SUM`/`AVG ... OVER`, named `WINDOW`
- Gaps-and-islands to find streaks
- Pivoting with `CASE WHEN`
- Statistics written in SQL: median, IQR outlier fences, correlation, rank correlation, slope

## How to run

You need MySQL 8.0 or newer.

### 1. Allow loading local files

On the server (needs an administrator account):

```sql
SET GLOBAL local_infile = 1;
```

When you are finished, you can switch it off again with `SET GLOBAL local_infile = 0;`.

### 2. Run the files in number order

**Option A: command line.** Start the client **from the project folder**, so the relative file
paths work:

```bash
mysql --local-infile=1 -u your_user -p
```

Then run each file, for example:

```sql
source sql/analysis/00_load_price_data.sql
source sql/analysis/01_look_at_data.sql
```

**Option B: MySQL Workbench.**

1. In the connection settings, open *Advanced* and add `OPT_LOCAL_INFILE=1` under *Others*, then reconnect.
2. In files `00` and `09`, replace `data/...` with the full path to the CSV file.
3. Open the files one by one and run them.

| Order | File | What it does |
|---|---|---|
| 00 | [00_load_price_data.sql](sql/analysis/00_load_price_data.sql) | Creates the database and loads the price data (run once) |
| 01 | [01_look_at_data.sql](sql/analysis/01_look_at_data.sql) | First look at the data |
| 02 | [02_check_data_quality.sql](sql/analysis/02_check_data_quality.sql) | Data quality checks |
| 03 | [03_prepare_price_view.sql](sql/analysis/03_prepare_price_view.sql) | Creates the clean view `v_prices` |
| 04 | [04_check_outliers.sql](sql/analysis/04_check_outliers.sql) | Finds abnormal values |
| 05 | [05_q1_average_price.sql](sql/analysis/05_q1_average_price.sql) | Question 1 |
| 06 | [06_q2_hour_of_day.sql](sql/analysis/06_q2_hour_of_day.sql) | Question 2 |
| 07 | [07_q3_monthly.sql](sql/analysis/07_q3_monthly.sql) | Question 3 |
| 08 | [08_q4_negative_prices.sql](sql/analysis/08_q4_negative_prices.sql) | Question 4 |
| 09 | [09_q5_load_wind_tables.sql](sql/analysis/09_q5_load_wind_tables.sql) | Creates and loads the two wind tables |
| 10 | [10_q5_check_wind_and_create_view.sql](sql/analysis/10_q5_check_wind_and_create_view.sql) | Checks the wind data and creates the view `v_wind_price` |
| 11 | [11_q5_wind_vs_price.sql](sql/analysis/11_q5_wind_vs_price.sql) | Question 5 analysis |
| 12 | [12_final_answers.sql](sql/analysis/12_final_answers.sql) | Summary query and all answers |

Each query has a `-- RESULT:` comment describing the output.

## Limitations

- These are **wholesale** prices. A household bill also includes grid fees, taxes, VAT and the supplier's margin.
- Averages are not weighted by consumption.
- Only one year of data, so seasonal patterns cannot be confirmed.
- Neighbouring countries' production and fuel prices are not included in the explanation.
- Correlation is not proof of cause.
