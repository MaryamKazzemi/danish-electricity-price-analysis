-- ==========================================================================
-- STEP 00 | LOAD THE PRICE DATA
-- ==========================================================================
-- Goal: create the database and the raw price table, then fill it from the CSV file.
-- Source: Energi Data Service (Energinet), dataset DayAheadPrices.
--
-- Before running:
--   * LOCAL loading must be allowed on the server:  SET GLOBAL local_infile = 1;
--     (needs an administrator account) and in the client (see the README).
--   * The file path below is relative to the project folder. In MySQL Workbench,
--     replace it with the full path, e.g. 'C:/your/folder/data/day_ahead_prices.csv'.
--
-- Run this file ONCE. Running it again would add every row a second time.
-- To reload, first run:  TRUNCATE TABLE day_ahead_prices;

CREATE DATABASE IF NOT EXISTS energy_project;
USE energy_project;

-- 00.1 Raw price table: one row = one area during one 15-minute period.
CREATE TABLE IF NOT EXISTS day_ahead_prices (
    TimeUTC             DATETIME,
    TimeDK              DATETIME,
    PriceArea           VARCHAR(10),
    DayAheadPriceEUR    DECIMAL(12,6),
    DayAheadPriceDKK    DECIMAL(12,6)
);

-- 00.2 Load the CSV file (semicolon separated, first line = column names).
LOAD DATA LOCAL INFILE 'data/day_ahead_prices.csv'
INTO TABLE day_ahead_prices
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ';'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(TimeUTC, TimeDK, PriceArea, DayAheadPriceEUR, DayAheadPriceDKK);

-- 00.3 Check the load. LOCAL loading reports bad values as warnings, not errors.
SHOW WARNINGS;
SELECT COUNT(*) AS n_rows FROM day_ahead_prices;
-- RESULT: no warnings, 209,664 rows.
