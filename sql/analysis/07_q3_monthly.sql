-- ==========================================================================
-- STEP 07 of 12 | QUESTION 3
-- ==========================================================================
-- Which months are cheaper or more expensive?
-- Plan: average per month, compare with the yearly average, then look at volatility.
-- Note: the data ends on 30 October, so October 2026 has 30 days.

USE energy_project;

-- 07.1 Monthly average for DK1 and DK2, with rank (1 = cheapest) and the gap
WITH monthly AS (
    SELECT ym,
           COUNT(DISTINCT dk_date) AS days_in_data,
           ROUND(AVG(CASE WHEN area = 'DK1' THEN dkk_mwh END), 2) AS dk1_dkk,
           ROUND(AVG(CASE WHEN area = 'DK2' THEN dkk_mwh END), 2) AS dk2_dkk
    FROM v_prices
    WHERE area IN ('DK1', 'DK2')
    GROUP BY ym
)
SELECT ym, days_in_data, dk1_dkk, dk2_dkk,
       ROUND(dk2_dkk - dk1_dkk, 2)       AS dk2_minus_dk1,
       RANK() OVER (ORDER BY dk1_dkk)    AS dk1_rank_cheapest,
       RANK() OVER (ORDER BY dk2_dkk)    AS dk2_rank_cheapest
FROM monthly
ORDER BY ym;
-- RESULT: DK1 cheapest 2025-12 (615.79), DK2 cheapest 2026-04 (593.03).
--         Most expensive 2026-10 (DK1 1,170.59, DK2 1,194.91). Biggest area gap: 2026-02 (129).

-- 07.2 Monthly average vs the yearly average: index 100 = yearly average (DK1)
WITH monthly AS (
    SELECT ym, AVG(dkk_mwh) AS avg_dkk
    FROM v_prices WHERE area = 'DK1' GROUP BY ym
), yearly AS (
    SELECT AVG(dkk_mwh) AS year_avg FROM v_prices WHERE area = 'DK1'
)
SELECT m.ym,
       ROUND(m.avg_dkk, 2)                  AS avg_dkk,
       ROUND(100 * m.avg_dkk / y.year_avg)  AS index_vs_year
FROM monthly m CROSS JOIN yearly y
ORDER BY m.ym;
-- RESULT: index 77 in December and April, 145 in October (100 = yearly average).

-- 07.3 Volatility per month (how unstable?), DK1: min, max, standard deviation
SELECT ym,
       MIN(dkk_mwh)                  AS min_dkk,
       MAX(dkk_mwh)                  AS max_dkk,
       ROUND(STDDEV_POP(dkk_mwh), 1) AS stddev_dkk
FROM v_prices
WHERE area = 'DK1'
GROUP BY ym
ORDER BY ym;
-- RESULT: largest spread in 2026-09 (stddev 643) and 2026-06 (615), smallest in 2026-02 (186).

-- ==========================================================================
-- SOLUTION
-- ==========================================================================
-- Cheapest: December 2025 and April 2026 (about 600-620 DKK/MWh).
-- Most expensive: October 2026 (about 1,170-1,195), then September and August.
-- Careful: one year of data cannot show whether this repeats every year.
