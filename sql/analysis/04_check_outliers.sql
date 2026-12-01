-- ==========================================================================
-- STEP 04 of 12 | FIND ABNORMAL VALUES
-- ==========================================================================
-- Goal: market price limits can change, so let the data show its own suspects.
-- A flag means 'look at this', NOT 'delete this': real spikes are valid data.

USE energy_project;

-- 04.1 STATISTICAL FENCES per area (IQR method).
-- Q1/Q3 = 25th/75th percentile. "Extreme" = above Q3 + 3*IQR or below Q1 - 3*IQR.
-- (3 instead of the usual 1.5, because electricity prices naturally have heavy tails.)
WITH ranked AS (
    SELECT area, eur_mwh,
           ROW_NUMBER() OVER (PARTITION BY area ORDER BY eur_mwh) AS rn,
           COUNT(*)     OVER (PARTITION BY area)                  AS n
    FROM v_prices
), quartiles AS (
    SELECT area,
           MAX(CASE WHEN rn = CEIL(0.25 * n) THEN eur_mwh END) AS q1,
           MAX(CASE WHEN rn = CEIL(0.75 * n) THEN eur_mwh END) AS q3
    FROM ranked
    GROUP BY area
), fences AS (
    SELECT area, q1, q3,
           q1 - 3 * (q3 - q1) AS low_fence,
           q3 + 3 * (q3 - q1) AS high_fence
    FROM quartiles
)
SELECT f.area,
       ROUND(f.q1, 1) AS q1, ROUND(f.q3, 1) AS q3,
       ROUND(f.low_fence, 1)  AS low_fence,
       ROUND(f.high_fence, 1) AS high_fence,
       SUM(p.eur_mwh < f.low_fence)  AS n_below,
       SUM(p.eur_mwh > f.high_fence) AS n_above
FROM fences f
JOIN v_prices p ON p.area = f.area
GROUP BY f.area, f.q1, f.q3, f.low_fence, f.high_fence
ORDER BY f.area;
-- RESULT: above the high fence: DK1 153, DK2 149, DE 189 periods. Below the low fence: only DE (63).

-- 04.2 SUDDEN JUMPS: price change vs the previous 15 minutes, per area.
-- A real market moves in steps; a jump of several hundred EUR in one step deserves a look.
WITH steps AS (
    SELECT area, TimeDK, eur_mwh,
           LAG(eur_mwh) OVER (PARTITION BY area ORDER BY TimeUTC) AS prev_eur
    FROM v_prices
)
SELECT area, TimeDK, prev_eur, eur_mwh, ROUND(eur_mwh - prev_eur, 1) AS jump
FROM steps
WHERE ABS(eur_mwh - prev_eur) > 300
ORDER BY ABS(eur_mwh - prev_eur) DESC
LIMIT 10;
-- RESULT: only one jump above 300 EUR: DK2 on 17 Feb 2026, from 911 to 352.

-- 04.3 CROSS-AREA CHECK: is one area far away from its neighbours at the same moment?
-- Compare DK1 and DK2 with the average of the other 5 areas on the same timestamp.
-- A price that nobody else shares is either a local event or an error.
WITH t AS (
    SELECT TimeUTC, TimeDK, area, eur_mwh,
           (SUM(eur_mwh) OVER (PARTITION BY TimeUTC) - eur_mwh) / 5 AS avg_others
    FROM v_prices
)
SELECT area, TimeDK, eur_mwh, ROUND(avg_others, 1) AS avg_others,
       ROUND(eur_mwh - avg_others, 1) AS gap
FROM t
WHERE area IN ('DK1', 'DK2')
ORDER BY ABS(eur_mwh - avg_others) DESC
LIMIT 10;
-- RESULT: the largest gap is DK2 on 17 Feb 17:45: 911 while the other areas average 124.

-- 04.4 STUCK VALUES: the same price repeated for many periods in a row
-- (a sign of a frozen feed). Gaps-and-islands again: here a streak = same price.
WITH numbered AS (
    SELECT area, TimeDK, eur_mwh,
           ROW_NUMBER() OVER (PARTITION BY area ORDER BY TimeUTC) AS rn_all,
           ROW_NUMBER() OVER (PARTITION BY area, eur_mwh ORDER BY TimeUTC) AS rn_same
    FROM v_prices
)
SELECT area, eur_mwh AS repeated_price, MIN(TimeDK) AS from_dk, COUNT(*) AS periods_in_a_row
FROM numbered
GROUP BY area, eur_mwh, (rn_all - rn_same)
HAVING COUNT(*) >= 6
ORDER BY COUNT(*) DESC
LIMIT 10;
-- RESULT: only prices of 0.00 or -0.01, at most 19 periods in a row. Not a frozen feed.

-- 04.5 TIME-AXIS CHECK: is every step exactly 15 minutes in UTC? (gaps or repeats)
WITH gaps AS (
    SELECT area, TimeUTC,
           TIMESTAMPDIFF(MINUTE, LAG(TimeUTC) OVER (PARTITION BY area ORDER BY TimeUTC), TimeUTC) AS minutes_since_prev
    FROM v_prices
)
SELECT minutes_since_prev, COUNT(*) AS n
FROM gaps
GROUP BY minutes_since_prev
ORDER BY minutes_since_prev;
-- RESULT: every step is 15 minutes (6 empty values = the first row of each area).

-- ==========================================================================
-- SOLUTION
-- ==========================================================================
-- No row is a data error, so nothing is deleted.
-- One real anomaly: DK2 on 17 February 2026. Keep it and mention it.
