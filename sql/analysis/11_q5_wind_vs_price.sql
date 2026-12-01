-- ==========================================================================
-- STEP 11 of 12 | QUESTION 5: ANALYSIS
-- ==========================================================================
-- How are wind production and price related?
-- Uses the view v_wind_price (step 10): one row = one area during one hour.
-- price_dkk = DKK per MWh. wind_mwh = wind energy produced in that area in that hour.
-- Queries keep only checked rows (wind_ok = 1, or demand_ok = 1 when demand is used).

USE energy_project;

-- 11.1 Correlation and slope.
-- Correlation r is between -1 and +1: below 0 means "more wind, lower price".
-- MySQL has no CORR(), so we write the formula:  r = covariance / (stddev x * stddev y)
-- Slope = average price change (DKK/MWh) for 1,000 MWh more wind in the same hour.
SELECT area,
       COUNT(*) AS n_hours,
       ROUND((AVG(wind_mwh * price_dkk) - AVG(wind_mwh) * AVG(price_dkk))
             / (STDDEV_POP(wind_mwh) * STDDEV_POP(price_dkk)), 3)                    AS corr_r,
       ROUND(1000 * (AVG(wind_mwh * price_dkk) - AVG(wind_mwh) * AVG(price_dkk))
             / VAR_POP(wind_mwh), 1)                                                 AS dkk_per_1000_mwh,
       ROUND(POWER((AVG(wind_mwh * price_dkk) - AVG(wind_mwh) * AVG(price_dkk))
             / (STDDEV_POP(wind_mwh) * STDDEV_POP(price_dkk)), 2), 3)                AS r_squared
FROM v_wind_price
WHERE wind_ok
GROUP BY area;
-- RESULT: r = -0.277 (DK1) and -0.255 (DK2). A weak negative link over all hours.

-- 11.2 The easiest view: split the hours into 5 equally large groups by wind (1 = calmest).
WITH grouped AS (
    SELECT area, wind_mwh, price_dkk, neg_quarters, n_quarters,
           NTILE(5) OVER (PARTITION BY area ORDER BY wind_mwh) AS wind_group
    FROM v_wind_price
    WHERE wind_ok
)
SELECT area, wind_group,
       COUNT(*)                                              AS n_hours,
       ROUND(MIN(wind_mwh))                                  AS wind_from,
       ROUND(MAX(wind_mwh))                                  AS wind_to,
       ROUND(AVG(price_dkk), 1)                              AS avg_price_dkk,
       ROUND(100 * SUM(neg_quarters) / SUM(n_quarters), 2)   AS pct_time_negative
FROM grouped
GROUP BY area, wind_group
ORDER BY area, wind_group;
-- RESULT: calmest to windiest fifth: DK1 899 -> 590, DK2 935 -> 601 DKK/MWh.
--         (In DK1 group 2 is slightly dearer than group 1.)

-- 11.3 Rank correlation (Spearman): the same formula on ranks instead of values.
-- Extreme price spikes cannot dominate it, so it is a robustness check on 11.1.
-- Tied values get their average rank.
WITH ranked AS (
    SELECT area,
           RANK() OVER (PARTITION BY area ORDER BY wind_mwh)
             + (COUNT(*) OVER (PARTITION BY area, wind_mwh) - 1) / 2   AS wind_rank,
           RANK() OVER (PARTITION BY area ORDER BY price_dkk)
             + (COUNT(*) OVER (PARTITION BY area, price_dkk) - 1) / 2  AS price_rank
    FROM v_wind_price
    WHERE wind_ok
)
SELECT area,
       ROUND((AVG(wind_rank * price_rank) - AVG(wind_rank) * AVG(price_rank))
             / (STDDEV_POP(wind_rank) * STDDEV_POP(price_rank)), 3) AS rank_corr
FROM ranked
GROUP BY area;
-- RESULT: rank correlation -0.292 (DK1), -0.254 (DK2). Spikes do not create the link.

-- 11.4 Fair comparison. Wind, demand and price all change with month and time of day.
-- So we compare each hour only with the same clock hour in the same month:
-- subtract that group's average from both wind and price, then correlate the differences.
WITH diffs AS (
    SELECT area,
           wind_mwh  - AVG(wind_mwh)  OVER (PARTITION BY area, ym, dk_hour) AS wind_diff,
           price_dkk - AVG(price_dkk) OVER (PARTITION BY area, ym, dk_hour) AS price_diff
    FROM v_wind_price
    WHERE wind_ok
)
SELECT area,
       ROUND(AVG(wind_diff * price_diff)
             / SQRT(AVG(wind_diff * wind_diff) * AVG(price_diff * price_diff)), 3) AS corr_same_month_hour,
       ROUND(1000 * AVG(wind_diff * price_diff) / AVG(wind_diff * wind_diff), 1)   AS dkk_per_1000_mwh
FROM diffs
GROUP BY area;
-- RESULT: within the same month and hour: r = -0.469 (DK1), -0.498 (DK2).
--         Per 1,000 MWh more wind: -120 (DK1) and -402 (DK2) DKK/MWh.

-- 11.5 Month by month: is the relationship there all year?
SELECT area, ym,
       COUNT(*)                      AS n_hours,
       ROUND(AVG(wind_mwh))          AS avg_wind_mwh,
       ROUND(AVG(price_dkk), 1)      AS avg_price_dkk,
       ROUND((AVG(wind_mwh * price_dkk) - AVG(wind_mwh) * AVG(price_dkk))
             / (STDDEV_POP(wind_mwh) * STDDEV_POP(price_dkk)), 3) AS corr_r
FROM v_wind_price
WHERE wind_ok
GROUP BY area, ym
ORDER BY area, ym;
-- RESULT: negative in all 12 months in DK1 and in 11 of 12 in DK2 (May: +0.09).

-- 11.6 Does wind explain which MONTHS are expensive (question 3)?
-- Correlation between the 12 monthly averages (only 12 points, so a rough indication).
WITH monthly AS (
    SELECT area, ym, AVG(wind_mwh) AS wind, AVG(price_dkk) AS price
    FROM v_wind_price
    WHERE wind_ok
    GROUP BY area, ym
)
SELECT area,
       COUNT(*) AS n_months,
       ROUND((AVG(wind * price) - AVG(wind) * AVG(price))
             / (STDDEV_POP(wind) * STDDEV_POP(price)), 3) AS corr_monthly
FROM monthly
GROUP BY area;
-- RESULT: +0.221 and +0.236 on 12 monthly averages: windier months were NOT cheaper.

-- 11.7 Negative prices (question 4): were those hours windier, sunnier or lower in demand
-- than USUAL? "Usual" = the average of the same clock hour in the same month.
-- 100 = usual, 120 = 20% more than usual. An hour is negative when its AVERAGE price is below 0.
WITH compared AS (
    SELECT area, price_dkk, wind_mwh, solar_mwh, demand_mwh,
           AVG(wind_mwh)   OVER w AS usual_wind,
           AVG(solar_mwh)  OVER w AS usual_solar,
           AVG(demand_mwh) OVER w AS usual_demand
    FROM v_wind_price
    WHERE demand_ok
    WINDOW w AS (PARTITION BY area, ym, dk_hour)
)
SELECT area,
       COUNT(*)                                           AS negative_hours,
       ROUND(100 * SUM(wind_mwh)   / SUM(usual_wind))     AS wind_vs_usual,
       ROUND(100 * SUM(solar_mwh)  / SUM(usual_solar))    AS solar_vs_usual,
       ROUND(100 * SUM(demand_mwh) / SUM(usual_demand))   AS demand_vs_usual
FROM compared
WHERE price_dkk < 0
GROUP BY area;
-- RESULT: compared with usual, negative hours had: DK1 wind 110, solar 58, demand 106.
--         DK2 wind 70, solar 92, demand 96.

-- 11.8 Careful: does the price also change production? Split by type of plant.
-- Large plants can switch down when prices are negative; small rooftop solar usually does not.
-- Each value is production compared with USUAL for that month and clock hour (100 = usual).
-- Only hours where small solar produces (usual > 1 MWh), so mainly daylight.
WITH parts AS (
    SELECT v.area, v.ym, v.dk_hour, v.price_dkk,
           w.OffshoreWindGe100MW_MWh                                 AS offshore_large,
           w.OnshoreWindGe50kW_MWh                                   AS onshore,
           w.SolarPowerGe40kW_MWh                                    AS solar_large,
           w.SolarPowerLt10kW_MWh + w.SolarPowerGe10Lt40kW_MWh       AS solar_small
    FROM v_wind_price v
    JOIN wind_hourly w ON w.PriceArea = v.area AND w.HourUTC = v.hour_utc
    WHERE v.wind_ok
),
compared AS (
    SELECT parts.*,
           AVG(offshore_large) OVER g AS usual_offshore,
           AVG(onshore)        OVER g AS usual_onshore,
           AVG(solar_large)    OVER g AS usual_solar_large,
           AVG(solar_small)    OVER g AS usual_solar_small
    FROM parts
    WINDOW g AS (PARTITION BY area, ym, dk_hour)
)
SELECT area,
       CASE WHEN price_dkk < -20 THEN '1 clearly negative (below -20)'
            WHEN price_dkk < 0   THEN '2 slightly negative'
            WHEN price_dkk < 100 THEN '3 from 0 to 100'
            ELSE                      '4 100 or more' END           AS price_group,
       COUNT(*)                                                     AS n_hours,
       ROUND(100 * SUM(offshore_large) / SUM(usual_offshore))       AS offshore_large,
       ROUND(100 * SUM(onshore)        / SUM(usual_onshore))        AS onshore,
       ROUND(100 * SUM(solar_large)    / SUM(usual_solar_large))    AS solar_large,
       ROUND(100 * SUM(solar_small)    / SUM(usual_solar_small))    AS solar_small
FROM compared
WHERE usual_solar_small > 1
GROUP BY area, price_group
ORDER BY area, price_group;
-- RESULT: clearly negative hours: large offshore wind only 27 (DK1) and 15 (DK2),
--         large solar 42 in DK1, while small solar is 100 and 121.
--         It looks like large plants switch down when prices are negative.

-- 11.9 The daily pattern (question 2): wind, solar, demand and price per clock hour.
SELECT area, dk_hour,
       ROUND(AVG(wind_mwh))       AS avg_wind,
       ROUND(AVG(solar_mwh))      AS avg_solar,
       ROUND(AVG(demand_mwh))     AS avg_demand,
       ROUND(AVG(price_dkk), 1)   AS avg_price_dkk
FROM v_wind_price
WHERE demand_ok
GROUP BY area, dk_hour
ORDER BY area, dk_hour;
-- RESULT: DK1 wind is almost flat over the day. Solar peaks at 12:00; price is lowest at 13:00.

-- 11.10 What matters more: wind alone, or the demand that wind and sun do NOT cover?
-- residual demand = demand - wind - solar (what other plants and imports must supply).
WITH base AS (
    SELECT area, price_dkk AS y,
           wind_mwh                           AS x1,
           wind_mwh / demand_mwh              AS x2,
           demand_mwh - wind_mwh - solar_mwh  AS x3
    FROM v_wind_price
    WHERE demand_ok
)
SELECT area,
       ROUND((AVG(x1 * y) - AVG(x1) * AVG(y)) / (STDDEV_POP(x1) * STDDEV_POP(y)), 3) AS corr_wind,
       ROUND((AVG(x2 * y) - AVG(x2) * AVG(y)) / (STDDEV_POP(x2) * STDDEV_POP(y)), 3) AS corr_wind_share,
       ROUND((AVG(x3 * y) - AVG(x3) * AVG(y)) / (STDDEV_POP(x3) * STDDEV_POP(y)), 3) AS corr_residual_demand
FROM base
GROUP BY area;
-- RESULT: residual demand: r = +0.272 (DK1) and +0.344 (DK2).

-- 11.11 Sensitivity: how much did the flagged data matter? Same as 11.1, three ways.
SELECT area,
       version_used,
       COUNT(*) AS n_hours,
       ROUND((AVG(x * y) - AVG(x) * AVG(y)) / (STDDEV_POP(x) * STDDEV_POP(y)), 3) AS corr_r
FROM (
    SELECT area, '1 flagged hours removed' AS version_used, wind_mwh AS x, price_dkk AS y
    FROM v_wind_price WHERE wind_ok
    UNION ALL
    SELECT area, '2 all hours, unchecked', wind_mwh, price_dkk
    FROM v_wind_price
    UNION ALL
    SELECT v.area, '3 all hours, second source',
           c.OffshoreWindPower + c.OnshoreWindPower, v.price_dkk
    FROM v_wind_price v
    JOIN wind_check_hourly c ON c.PriceArea = v.area AND c.TimeUTC = v.hour_utc
) AS versions
GROUP BY area, version_used
ORDER BY area, version_used;
-- RESULT: DK1: -0.277 / -0.258 / -0.277. DK2: -0.255 / -0.249 / -0.258. Small effect.

-- 11.12 One example day to see it happen: DK1 on 5 April 2026 (the longest negative streak).
SELECT dk_hour,
       ROUND(price_dkk)  AS price_dkk,
       ROUND(wind_mwh)   AS wind_mwh,
       ROUND(solar_mwh)  AS solar_mwh,
       ROUND(demand_mwh) AS demand_mwh
FROM v_wind_price
WHERE area = 'DK1' AND dk_date = '2026-04-05'
ORDER BY hour_utc;
-- RESULT: price falls to -190 at 14:00 while wind drops to 1,191 MWh,
--         and wind is back at 3,002 MWh at 18:00 when the price is no longer negative.

-- ==========================================================================
-- SOLUTION
-- ==========================================================================
-- More wind goes together with lower prices in both DK1 and DK2.
-- The windiest fifth of hours was about one third cheaper than the calmest fifth.
-- Within the same month and clock hour the link is moderate (r about -0.5).
-- Wind does not explain which months are expensive or the daily price pattern.
-- Correlation is not proof of cause, and negative prices also reduce production.
