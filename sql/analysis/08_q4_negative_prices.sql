-- ==========================================================================
-- STEP 08 of 12 | QUESTION 4
-- ==========================================================================
-- How often are prices negative, and when?
-- Plan: count negative periods (4 periods = 1 hour), then split by month, hour,
-- weekday/weekend and area, and find the longest unbroken streaks.

USE energy_project;

-- 08.1 Frequency per area (DK1, DK2 plus neighbours for context).
-- lowest price is shown in EUR on purpose: neighbours compare fairly only in one common currency.
SELECT area,
       SUM(dkk_mwh < 0)                              AS neg_periods,
       ROUND(SUM(dkk_mwh < 0) / 4, 1)                AS neg_hours,
       ROUND(100 * AVG(dkk_mwh < 0), 2)              AS pct_of_time,
       SUM(dkk_mwh = 0)                              AS zero_periods,
       MIN(eur_mwh)                                   AS lowest_eur
FROM v_prices
GROUP BY area
ORDER BY area;
-- RESULT: DK1 207.8 hours (2.38%), DK2 92.8 hours (1.06%), DE 465 hours (5.32%).

-- 08.2 By month: negative hours and % of the month (DK1 and DK2)
SELECT ym,
       ROUND(SUM(CASE WHEN area = 'DK1' AND dkk_mwh < 0 THEN 1 ELSE 0 END) / 4, 1) AS dk1_neg_hours,
       ROUND(SUM(CASE WHEN area = 'DK2' AND dkk_mwh < 0 THEN 1 ELSE 0 END) / 4, 1) AS dk2_neg_hours,
       ROUND(100 * AVG(CASE WHEN area = 'DK1' THEN dkk_mwh < 0 END), 2)           AS dk1_pct,
       ROUND(100 * AVG(CASE WHEN area = 'DK2' THEN dkk_mwh < 0 END), 2)           AS dk2_pct
FROM v_prices
WHERE area IN ('DK1', 'DK2')
GROUP BY ym
ORDER BY ym;
-- RESULT: none from November to February. Most in DK1: April, May and July (about 50 hours each).

-- 08.3 By hour of day: when do negatives happen?
SELECT dk_hour,
       ROUND(SUM(CASE WHEN area = 'DK1' AND dkk_mwh < 0 THEN 1 ELSE 0 END) / 4, 1) AS dk1_neg_hours,
       ROUND(SUM(CASE WHEN area = 'DK2' AND dkk_mwh < 0 THEN 1 ELSE 0 END) / 4, 1) AS dk2_neg_hours
FROM v_prices
WHERE area IN ('DK1', 'DK2')
GROUP BY dk_hour
ORDER BY dk_hour;
-- RESULT: most between 12:00 and 15:00. None from 20:00 to 01:59.

-- 08.4 Workday vs weekend, DK1 (share of time negative)
SELECT CASE WHEN dk_weekday >= 5 THEN 'weekend' ELSE 'workday' END AS day_type,
       ROUND(100 * AVG(dkk_mwh < 0), 2) AS pct_negative_dk1,
       SUM(dkk_mwh < 0)                 AS neg_periods
FROM v_prices
WHERE area = 'DK1'
GROUP BY day_type;
-- RESULT: DK1 negative 5.51% of weekend time and 1.13% of workday time.

-- 08.5 Do DK1 and DK2 go negative together? (same timestamp)
WITH paired AS (
    SELECT TimeUTC,
           MAX(CASE WHEN area = 'DK1' THEN dkk_mwh END) AS dk1,
           MAX(CASE WHEN area = 'DK2' THEN dkk_mwh END) AS dk2
    FROM v_prices
    WHERE area IN ('DK1', 'DK2')
    GROUP BY TimeUTC
)
SELECT SUM(dk1 < 0 AND dk2 < 0)  AS both_negative,
       SUM(dk1 < 0 AND dk2 >= 0) AS only_dk1,
       SUM(dk1 >= 0 AND dk2 < 0) AS only_dk2
FROM paired;
-- RESULT: both negative 354 periods, only DK1 477, only DK2 17.

-- 08.6 Longest negative streaks in DK1 ("gaps and islands" technique):
-- number all rows, number the negative rows separately; the difference is
-- constant inside one unbroken run, so it labels each streak.
WITH flagged AS (
    SELECT TimeUTC, TimeDK, dkk_mwh,
           ROW_NUMBER() OVER (ORDER BY TimeUTC) AS rn_all,
           ROW_NUMBER() OVER (PARTITION BY (dkk_mwh < 0) ORDER BY TimeUTC) AS rn_flag
    FROM v_prices
    WHERE area = 'DK1'
)
SELECT MIN(TimeDK)               AS streak_start_dk,
       MAX(TimeDK)               AS streak_last_period_dk,
       COUNT(*) / 4              AS hours,
       ROUND(AVG(dkk_mwh), 2)    AS avg_price
FROM flagged
WHERE dkk_mwh < 0
GROUP BY (rn_all - rn_flag)
ORDER BY COUNT(*) DESC
LIMIT 5;
-- RESULT: longest streaks: 5 April (10 h), 6 April (9.5 h), 13 June, 7 June, 24 May.
--         These are Easter, a weekend and Whit Sunday: days with low demand.

-- ==========================================================================
-- SOLUTION
-- ==========================================================================
-- Negative prices are rare: about 208 hours (2.4%) in DK1 and 93 hours (1.1%) in DK2.
-- They happen from March to October, mostly around midday, at weekends and holidays.
-- The likely reasons are tested with production data in step 11.
