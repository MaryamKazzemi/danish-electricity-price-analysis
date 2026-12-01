-- ==========================================================================
-- STEP 02 of 12 | CHECK THE DATA QUALITY
-- ==========================================================================
-- Goal: can we trust the data? Check missing values, duplicates, completeness,
-- period, currency and extreme values BEFORE doing any analysis.

USE energy_project;

-- 02.1 Row counts, distinct timestamps and NULLs per area.
-- Expect: n_rows = distinct_ts (no duplicates), nulls = 0.
SELECT PriceArea,
       COUNT(*)                   AS n_rows,
       COUNT(DISTINCT TimeUTC)    AS distinct_ts,
       SUM(TimeUTC IS NULL OR TimeDK IS NULL
           OR DayAheadPriceEUR IS NULL OR DayAheadPriceDKK IS NULL) AS nulls
FROM day_ahead_prices
GROUP BY PriceArea;
-- RESULT: 34,944 rows and 34,944 distinct times in every area, 0 NULLs.

-- 02.2 Completeness: every Danish day should have 96 quarter-hours.
-- Only the two daylight-saving days may differ (23h = 92 rows, 25h = 100 rows).
SELECT DATE(TimeDK) AS dk_date, COUNT(*) AS n_rows
FROM day_ahead_prices
WHERE PriceArea = 'DK1'
GROUP BY DATE(TimeDK)
HAVING COUNT(*) <> 96;
-- RESULT: only 29 March 2026 (92 rows) and 25 October 2026 (100 rows).
--         These are the clock-change days (23 and 25 hours). Not an error.

-- 02.3 Period check: should be 1 Nov 2025 00:00 to 30 Oct 2026 23:45 Danish time.
SELECT MIN(TimeDK) AS first_dk, MAX(TimeDK) AS last_dk FROM day_ahead_prices;
-- RESULT: 1 Nov 2025 00:00 to 30 Oct 2026 23:45.

-- 02.4 Currency consistency: DKK/EUR should be about 7.46-7.48 everywhere (Denmark's peg).
SELECT PriceArea,
       ROUND(MIN(DayAheadPriceDKK / DayAheadPriceEUR), 4) AS min_rate,
       ROUND(MAX(DayAheadPriceDKK / DayAheadPriceEUR), 4) AS max_rate
FROM day_ahead_prices
WHERE DayAheadPriceEUR <> 0
GROUP BY PriceArea;
-- RESULT: between 7.4656 and 7.4759 in all areas. Consistent.

-- 02.5 Outlier sanity: do the min/max prices of each area look plausible?
-- Rule of thumb (from memory, verify before quoting): the EU day-ahead market has a
-- price floor of -500 EUR/MWh and a very high cap (thousands of EUR/MWh).
-- Germany's min of about -499.99 sits right at the floor; all maxima are far below the cap.
-- This is only a first look. Limits can change, so file 04_check_outliers.sql
-- finds abnormal values from the data itself (fences, jumps, neighbours, stuck values).
SELECT PriceArea, MIN(DayAheadPriceEUR) AS min_eur, MAX(DayAheadPriceEUR) AS max_eur
FROM day_ahead_prices
GROUP BY PriceArea;
-- RESULT: lowest -499.99 EUR (DE), highest 911.14 EUR (DK2).
--         DK1: -42.09 to 786.83. DK2: -15.81 to 911.14.

-- ==========================================================================
-- SOLUTION
-- ==========================================================================
-- No missing values, no duplicates, no unexplained gaps. The data can be used.
