-- ==========================================================================
-- STEP 06 of 12 | QUESTION 2
-- ==========================================================================
-- Which hours of the day are cheapest and most expensive?
-- Plan: average per Danish clock hour, then check summer/winter and weekdays/weekends.

USE energy_project;

-- 06.1 Average price per hour, DK1 and DK2 side by side, with ranks (1 = cheapest)
WITH hourly AS (
    SELECT dk_hour,
           ROUND(AVG(CASE WHEN area = 'DK1' THEN dkk_mwh END), 2) AS dk1_dkk,
           ROUND(AVG(CASE WHEN area = 'DK2' THEN dkk_mwh END), 2) AS dk2_dkk
    FROM v_prices
    WHERE area IN ('DK1', 'DK2')
    GROUP BY dk_hour
)
SELECT dk_hour, dk1_dkk, dk2_dkk,
       RANK() OVER (ORDER BY dk1_dkk) AS dk1_rank_cheapest,
       RANK() OVER (ORDER BY dk2_dkk) AS dk2_rank_cheapest
FROM hourly
ORDER BY dk_hour;
-- RESULT: cheapest 13:00 (DK1 449, DK2 482). Most expensive 19:00 (DK1 1,169, DK2 1,192).

-- 06.2 Same question, split by season. Solar power changes the daily shape.
-- summer = Apr-Sep, winter = Oct-Mar. DK1 only, to keep the output short.
SELECT dk_hour,
       ROUND(AVG(CASE WHEN MONTH(TimeDK) BETWEEN 4 AND 9 THEN dkk_mwh END), 2)     AS summer_dk1,
       ROUND(AVG(CASE WHEN MONTH(TimeDK) NOT BETWEEN 4 AND 9 THEN dkk_mwh END), 2) AS winter_dk1
FROM v_prices
WHERE area = 'DK1'
GROUP BY dk_hour
ORDER BY dk_hour;
-- RESULT: DK1 summer: 254 at 13:00 and 1,426 at 20:00. Winter: 646 and 907.

-- 06.3 Workdays vs weekends (dk_weekday 0-4 = Mon-Fri, 5-6 = Sat-Sun), DK1
SELECT dk_hour,
       ROUND(AVG(CASE WHEN dk_weekday <= 4 THEN dkk_mwh END), 2) AS workday_dk1,
       ROUND(AVG(CASE WHEN dk_weekday >= 5 THEN dkk_mwh END), 2) AS weekend_dk1
FROM v_prices
WHERE area = 'DK1'
GROUP BY dk_hour
ORDER BY dk_hour;
-- RESULT: DK1 at 13:00: workdays 518, weekends 277.

-- 06.4 How big is the daily swing? Cheapest vs priciest hour per area.
WITH hourly AS (
    SELECT area, dk_hour, AVG(dkk_mwh) AS avg_dkk
    FROM v_prices
    WHERE area IN ('DK1', 'DK2')
    GROUP BY area, dk_hour
)
SELECT area,
       ROUND(MIN(avg_dkk), 2)                AS cheapest_hour_avg,
       ROUND(MAX(avg_dkk), 2)                AS priciest_hour_avg,
       ROUND(MAX(avg_dkk) / MIN(avg_dkk), 2) AS ratio_max_to_min
FROM hourly
GROUP BY area;
-- RESULT: priciest hour / cheapest hour: DK1 2.60, DK2 2.47.

-- ==========================================================================
-- SOLUTION
-- ==========================================================================
-- Cheapest around 13:00, most expensive around 19:00-20:00 (about 2.5 times more).
-- The difference is much bigger in summer. Solar power is a likely reason (see 11.9).
