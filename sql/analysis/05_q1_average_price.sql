-- ==========================================================================
-- STEP 05 of 12 | QUESTION 1
-- ==========================================================================
-- What is the average price in DK1 and DK2, and which is more expensive?
-- Plan: average, then three checks: median, same-moment comparison, effect of big gaps.
-- Unit: DKK per MWh. Each 15-minute period counts equally (not weighted by consumption).

USE energy_project;

-- 05.1 Headline numbers per area
SELECT area,
       COUNT(*)                         AS n_periods,
       ROUND(AVG(dkk_mwh), 2)           AS avg_dkk_mwh,
       ROUND(STDDEV_POP(dkk_mwh), 2)    AS stddev_dkk,
       MIN(dkk_mwh)                     AS min_dkk,
       MAX(dkk_mwh)                     AS max_dkk
FROM v_prices
WHERE area IN ('DK1', 'DK2')
GROUP BY area;
-- RESULT: DK1 804.73, DK2 819.06 DKK/MWh.

-- 05.2 Median (MySQL has no MEDIAN(): take the middle row(s) with window functions).
-- Mean well above median means a few extreme spikes pull the average up.
WITH ranked AS (
    SELECT area, dkk_mwh,
           ROW_NUMBER() OVER (PARTITION BY area ORDER BY dkk_mwh) AS rn,
           COUNT(*)     OVER (PARTITION BY area)                  AS n
    FROM v_prices
    WHERE area IN ('DK1', 'DK2')
)
SELECT area, ROUND(AVG(dkk_mwh), 2) AS median_dkk_mwh
FROM ranked
WHERE rn IN (FLOOR((n + 1) / 2), CEIL((n + 1) / 2))
GROUP BY area;
-- RESULT: median DK1 782.90, DK2 798.02. DK2 is higher here too.

-- 05.3 Head-to-head: put DK1 and DK2 side by side on the SAME timestamp (pivot),
-- then ask how often each is more expensive. Difference = DK2 - DK1.
WITH paired AS (
    SELECT TimeUTC,
           MAX(CASE WHEN area = 'DK1' THEN dkk_mwh END) AS dk1,
           MAX(CASE WHEN area = 'DK2' THEN dkk_mwh END) AS dk2
    FROM v_prices
    WHERE area IN ('DK1', 'DK2')
    GROUP BY TimeUTC
)
SELECT COUNT(*)                                     AS n_periods,
       ROUND(AVG(dk2 - dk1), 2)                     AS avg_diff_dk2_minus_dk1,
       ROUND(100 * AVG(dk1 = dk2), 1)               AS pct_identical,
       ROUND(100 * AVG(dk2 > dk1), 1)               AS pct_dk2_pricier,
       ROUND(100 * AVG(dk2 < dk1), 1)               AS pct_dk1_pricier,
       ROUND(AVG(ABS(dk2 - dk1)), 2)                AS avg_abs_gap,
       MAX(dk2 - dk1)                               AS max_dk2_premium,
       MIN(dk2 - dk1)                               AS max_dk1_premium
FROM paired;
-- RESULT: same price 16.3% of the time, DK2 higher 47.1%, DK1 higher 36.6%.
--         Average difference DK2 - DK1 = 14.33.

-- 05.4 Is the DK2-DK1 gap driven by a few extreme periods?
-- Compare periods where the gap is larger than 400 DKK/MWh (about 54 EUR) with ordinary ones.
WITH paired AS (
    SELECT TimeUTC,
           MAX(CASE WHEN area = 'DK1' THEN dkk_mwh END) AS dk1,
           MAX(CASE WHEN area = 'DK2' THEN dkk_mwh END) AS dk2
    FROM v_prices
    WHERE area IN ('DK1', 'DK2')
    GROUP BY TimeUTC
)
SELECT CASE WHEN ABS(dk2 - dk1) > 400 THEN 'big gap (>400)' ELSE 'normal (<=400)' END AS bucket,
       COUNT(*)                     AS n_periods,
       ROUND(SUM(dk2 - dk1), 0)     AS total_gap_contribution,
       ROUND(AVG(dk2 - dk1), 2)     AS avg_gap
FROM paired
GROUP BY bucket;
-- RESULT: 523 periods (1.5%) have a gap above 400. They make up about 30% of the total gap.

-- ==========================================================================
-- SOLUTION
-- ==========================================================================
-- DK2 is slightly more expensive than DK1: 819.06 vs 804.73 DKK/MWh,
-- about 14 DKK/MWh (+1.8%). The median and the same-moment comparison agree.
