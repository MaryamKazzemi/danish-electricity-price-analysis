-- ==========================================================================
-- STEP 10 of 12 | QUESTION 5: CHECK AND PREPARE
-- ==========================================================================
-- Goal: check the wind data, then build one view with price and wind per hour.
-- Needs: view v_prices (step 03) and the two filled wind tables (step 09).

USE energy_project;

-- 10.1 Row counts: expect 8,736 hours per area, no duplicates, same period as the prices.
SELECT PriceArea,
       COUNT(*)                AS n_rows,
       COUNT(DISTINCT HourUTC) AS distinct_hours,
       MIN(HourDK)             AS first_dk,
       MAX(HourDK)             AS last_dk
FROM wind_hourly
GROUP BY PriceArea;
-- RESULT: 8,736 distinct hours per area, 1 Nov 2025 00:00 to 30 Oct 2026 23:00.

-- 10.2 Compare the two sources hour by hour, per day. Show only days where wind differs.
-- A ratio of 1.00 means they agree. A ratio near 2.00 means one source counts double.
SELECT w.PriceArea,
       DATE(w.HourDK) AS dk_date,
       ROUND(SUM(w.OffshoreWindLt100MW_MWh + w.OffshoreWindGe100MW_MWh
               + w.OnshoreWindLt50kW_MWh   + w.OnshoreWindGe50kW_MWh)) AS settlement_wind,
       ROUND(SUM(c.OffshoreWindPower + c.OnshoreWindPower))            AS check_wind,
       ROUND(SUM(w.OffshoreWindLt100MW_MWh + w.OffshoreWindGe100MW_MWh
               + w.OnshoreWindLt50kW_MWh   + w.OnshoreWindGe50kW_MWh)
             / SUM(c.OffshoreWindPower + c.OnshoreWindPower), 2)       AS ratio
FROM wind_hourly w
JOIN wind_check_hourly c ON c.PriceArea = w.PriceArea AND c.TimeUTC = w.HourUTC
GROUP BY w.PriceArea, DATE(w.HourDK)
HAVING ABS(ratio - 1) > 0.02
ORDER BY w.PriceArea, dk_date;
-- RESULT: only 27-30 October differ. Ratio 1.96 to 2.00 on 27-29 October:
--         the main data looks double counted on those days.

-- 10.3 THE CLEAN VIEW. One row = one area during one hour, with price and wind together.
--   The four 15-minute prices of an hour are averaged first.
--   The join uses UTC, because the Danish clock repeats one hour in October.
--   wind_ok   = 0 when the two sources differ by more than 20 MWh AND more than 5%.
--   demand_ok = 0 when wind_ok = 0, or consumption differs by more than 15%.
--   Nothing is deleted. The analysis queries simply filter on these flags.
CREATE OR REPLACE VIEW v_wind_price AS
WITH price_hour AS (
    SELECT area,
           TIMESTAMP(DATE(TimeUTC)) + INTERVAL HOUR(TimeUTC) HOUR AS hour_utc,
           COUNT(*)          AS n_quarters,
           AVG(dkk_mwh)      AS price_dkk,
           SUM(dkk_mwh < 0)  AS neg_quarters
    FROM v_prices
    WHERE area IN ('DK1', 'DK2')
    GROUP BY area, hour_utc
),
energy AS (
    SELECT w.PriceArea, w.HourUTC, w.HourDK,
           w.OffshoreWindLt100MW_MWh + w.OffshoreWindGe100MW_MWh
         + w.OnshoreWindLt50kW_MWh   + w.OnshoreWindGe50kW_MWh      AS wind_mwh,
           w.SolarPowerLt10kW_MWh    + w.SolarPowerGe10Lt40kW_MWh
         + w.SolarPowerGe40kW_MWh    + w.SolarPowerSelfConMWh       AS solar_mwh,
           w.GrossConsumptionMWh                                    AS demand_mwh,
           c.OffshoreWindPower + c.OnshoreWindPower                 AS check_wind_mwh,
           c.GrossCon                                               AS check_demand_mwh
    FROM wind_hourly w
    JOIN wind_check_hourly c ON c.PriceArea = w.PriceArea AND c.TimeUTC = w.HourUTC
),
flagged AS (
    SELECT energy.*,
           NOT (ABS(wind_mwh - check_wind_mwh) > 20
                AND ABS(wind_mwh - check_wind_mwh) > 0.05 * check_wind_mwh) AS wind_ok
    FROM energy
)
SELECT p.area,
       p.hour_utc,
       f.HourDK                            AS hour_dk,
       DATE(f.HourDK)                      AS dk_date,
       DATE_FORMAT(f.HourDK, '%Y-%m')      AS ym,
       HOUR(f.HourDK)                      AS dk_hour,
       p.n_quarters,
       CAST(p.price_dkk AS DOUBLE)         AS price_dkk,
       p.neg_quarters,
       CAST(f.wind_mwh AS DOUBLE)          AS wind_mwh,
       CAST(f.solar_mwh AS DOUBLE)         AS solar_mwh,
       CAST(f.demand_mwh AS DOUBLE)        AS demand_mwh,
       f.wind_ok,
       f.wind_ok AND ABS(f.demand_mwh / f.check_demand_mwh - 1) <= 0.15 AS demand_ok
FROM price_hour p
JOIN flagged f ON f.PriceArea = p.area AND f.HourUTC = p.hour_utc;
-- RESULT: view created.

-- 10.4 Check the join: every hour matched, each with four prices. Count the flagged hours.
SELECT area,
       COUNT(*)              AS n_hours,
       SUM(n_quarters <> 4)  AS hours_without_4_prices,
       SUM(NOT wind_ok)      AS wind_flagged,
       SUM(NOT demand_ok)    AS demand_flagged,
       MIN(CASE WHEN NOT wind_ok THEN hour_dk END) AS first_wind_flag,
       MAX(CASE WHEN NOT wind_ok THEN hour_dk END) AS last_wind_flag
FROM v_wind_price
GROUP BY area;
-- RESULT: 8,736 hours per area, each with 4 prices.
--         wind flagged: 72 hours per area. demand flagged: 96 (DK1) and 107 (DK2).

-- ==========================================================================
-- SOLUTION
-- ==========================================================================
-- The data is usable after flagging the faulty hours. Nothing is deleted or changed.
