-- ==========================================================================
-- STEP 12 of 12 | FINAL ANSWERS
-- ==========================================================================
-- One summary table, then the answers to the 5 questions.
-- Needs the views from steps 03 and 10.

USE energy_project;

-- 12.1 Headline numbers per area.
WITH price AS (
    SELECT area,
           ROUND(AVG(dkk_mwh), 2)            AS q1_avg_price_dkk,
           ROUND(100 * AVG(dkk_mwh < 0), 2)  AS q4_pct_time_negative
    FROM v_prices
    WHERE area IN ('DK1', 'DK2')
    GROUP BY area
),
wind AS (
    SELECT area,
           ROUND((AVG(wind_mwh * price_dkk) - AVG(wind_mwh) * AVG(price_dkk))
                 / (STDDEV_POP(wind_mwh) * STDDEV_POP(price_dkk)), 3) AS q5_wind_price_corr
    FROM v_wind_price
    WHERE wind_ok
    GROUP BY area
)
SELECT price.area, q1_avg_price_dkk, q4_pct_time_negative, q5_wind_price_corr
FROM price
JOIN wind ON wind.area = price.area
ORDER BY price.area;
-- RESULT: DK1 804.73 | 2.38 | -0.277
--         DK2 819.06 | 1.06 | -0.255

-- ==========================================================================
-- SOLUTION
-- ==========================================================================
-- Q1  DK2 is slightly more expensive: 819 vs 805 DKK/MWh (+1.8%).
-- Q2  Cheapest around 13:00, most expensive around 19:00-20:00.
-- Q3  Cheapest December 2025 and April 2026, most expensive October 2026.
-- Q4  Negative prices are rare (DK1 2.4%, DK2 1.1% of the time), March to October,
--     mostly around midday, at weekends and holidays.
-- Q5  More wind goes with lower prices. Windiest fifth of hours about one third
--     cheaper than the calmest. r about -0.5 within the same month and hour.
--
-- Limits: wholesale prices (not household bills), one year of data, neighbouring
-- countries and fuel prices not included, correlation is not proof of cause.
