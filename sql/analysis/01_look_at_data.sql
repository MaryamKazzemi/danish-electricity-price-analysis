-- ==========================================================================
-- STEP 01 of 12 | LOOK AT THE DATA
-- ==========================================================================
-- Goal: understand the table before analysing it. What is one row? Which units?
-- Run the files in number order: 00 to 12 (step 00 loads the price data).
--
-- The 5 questions:
--   Q1 What is the average price in DK1 and DK2, and which is higher?  (step 05)
--   Q2 Which hours of the day are cheapest and most expensive?         (step 06)
--   Q3 Which months are cheaper or more expensive?                     (step 07)
--   Q4 How often are prices negative, and when?                        (step 08)
--   Q5 How are wind production and price related?                      (steps 09-11)

USE energy_project;

-- 01.1 Which tables exist?
SHOW FULL TABLES;
-- RESULT: the raw price table is day_ahead_prices.

-- 01.2 Which columns, and which data types?
DESCRIBE day_ahead_prices;
-- RESULT: TimeUTC, TimeDK, PriceArea, DayAheadPriceEUR, DayAheadPriceDKK.
--         Prices are per MWh, in euro and in Danish kroner.

-- 01.3 A first look at some rows.
SELECT * FROM day_ahead_prices ORDER BY TimeUTC, PriceArea LIMIT 12;
-- RESULT: one row = one area during one 15-minute period.

-- 01.4 How big is the table, and which period does it cover?
SELECT COUNT(*)                  AS n_rows,
       COUNT(DISTINCT PriceArea) AS n_areas,
       MIN(TimeDK)               AS first_dk,
       MAX(TimeDK)               AS last_dk
FROM day_ahead_prices;
-- RESULT: 209,664 rows, 6 areas, 1 Nov 2025 00:00 to 30 Oct 2026 23:45.

-- 01.5 Rows per area.
SELECT PriceArea, COUNT(*) AS n_rows
FROM day_ahead_prices
GROUP BY PriceArea
ORDER BY PriceArea;
-- RESULT: DE, DK1, DK2, NO2, SE3 and SE4, each with 34,944 rows (364 days x 96).
