-- ==========================================================================
-- STEP 03 of 12 | PREPARE ONE CLEAN VIEW
-- ==========================================================================
-- Goal: define the helper columns (date, month, hour, weekday) once,
-- so that every later query uses the same definitions. The raw table is not changed.

USE energy_project;

-- 03.1 The view v_prices. Derived columns are computed once, here.
--   eur_mwh  : wholesale price in EUR per MWh (the market's own unit, used to compare countries)
--   dkk_mwh  : the same price in Danish kroner per MWh (used for the Danish questions Q1-Q4)
--   dk_hour  : hour of day in Danish clock time (0-23)
--   ym       : calendar month in Danish time, e.g. 2026-03
CREATE OR REPLACE VIEW v_prices AS
SELECT PriceArea                          AS area,
       TimeUTC,
       TimeDK,
       DATE(TimeDK)                       AS dk_date,
       DATE_FORMAT(TimeDK, '%Y-%m')       AS ym,
       HOUR(TimeDK)                       AS dk_hour,
       WEEKDAY(TimeDK)                    AS dk_weekday,   -- 0 = Monday ... 6 = Sunday
       DayAheadPriceEUR                   AS eur_mwh,
       DayAheadPriceDKK                   AS dkk_mwh
FROM day_ahead_prices;
-- RESULT: view created.

-- 03.2 Check the view: same number of rows as the table, and readable columns.
SELECT COUNT(*) AS n_rows, MIN(ym) AS first_month, MAX(ym) AS last_month FROM v_prices;
-- RESULT: 209,664 rows, months 2025-11 to 2026-10.

SELECT * FROM v_prices ORDER BY TimeUTC, area LIMIT 6;
-- RESULT: each row now also has dk_date, ym, dk_hour and dk_weekday.
