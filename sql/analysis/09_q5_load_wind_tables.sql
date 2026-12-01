-- ==========================================================================
-- STEP 09 of 12 | QUESTION 5: LOAD THE WIND DATA
-- ==========================================================================
-- How are wind production and price related? This needs a second dataset.
-- Source: Energi Data Service, DK1 and DK2, one row = one area during one HOUR.
--   wind_hourly       : ProductionConsumptionSettlement (main data)
--   wind_check_hourly : GenerationProdTypeExchange (second source for checking)
--
-- Before running:
--   * LOCAL loading must be allowed, as in step 00.
--   * The file paths below are relative to the project folder. In MySQL Workbench,
--     replace them with full paths.
--
-- Safe to run again: the primary keys stop duplicates, and REPLACE updates rows.
-- In the CSV files, \N means "no value" and is stored as NULL (not 0).

USE energy_project;

-- 09.1 Main wind table.
CREATE TABLE IF NOT EXISTS wind_hourly (
    HourUTC                      DATETIME    NOT NULL,
    HourDK                       DATETIME    NOT NULL,
    PriceArea                    VARCHAR(10) NOT NULL,
    CentralPowerMWh              DECIMAL(14,6),
    LocalPowerMWh                DECIMAL(14,6),
    CommercialPowerMWh           DECIMAL(14,6),
    LocalPowerSelfConMWh         DECIMAL(14,6),
    OffshoreWindLt100MW_MWh      DECIMAL(14,6),
    OffshoreWindGe100MW_MWh      DECIMAL(14,6),
    OnshoreWindLt50kW_MWh        DECIMAL(14,6),
    OnshoreWindGe50kW_MWh        DECIMAL(14,6),
    HydroPowerMWh                DECIMAL(14,6),
    SolarPowerLt10kW_MWh         DECIMAL(14,6),
    SolarPowerGe10Lt40kW_MWh     DECIMAL(14,6),
    SolarPowerGe40kW_MWh         DECIMAL(14,6),
    SolarPowerSelfConMWh         DECIMAL(14,6),
    UnknownProdMWh               DECIMAL(14,6),
    ExchangeNO_MWh               DECIMAL(14,6),
    ExchangeSE_MWh               DECIMAL(14,6),
    ExchangeGE_MWh               DECIMAL(14,6),
    ExchangeNL_MWh               DECIMAL(14,6),
    ExchangeGB_MWh               DECIMAL(14,6),
    ExchangeGreatBelt_MWh        DECIMAL(14,6),
    GrossConsumptionMWh          DECIMAL(14,6),
    GridLossTransmissionMWh      DECIMAL(14,6),
    GridLossInterconnectorsMWh   DECIMAL(14,6),
    GridLossDistributionMWh      DECIMAL(14,6),
    PowerToHeatMWh               DECIMAL(14,6),
    -- UTC, not Danish time: the Danish clock repeats one hour in October.
    PRIMARY KEY (PriceArea, HourUTC)
);

-- 09.2 Check table: only the columns needed for checking.
CREATE TABLE IF NOT EXISTS wind_check_hourly (
    TimeUTC             DATETIME    NOT NULL,
    PriceArea           VARCHAR(10) NOT NULL,
    Version             VARCHAR(20),
    OffshoreWindPower   DECIMAL(14,6),
    OnshoreWindPower    DECIMAL(14,6),
    SolarPower          DECIMAL(14,6),
    SolarPowerSelfCon   DECIMAL(14,6),
    GrossCon            DECIMAL(14,6),
    PRIMARY KEY (PriceArea, TimeUTC)
);

-- 09.3 Load the main wind data.
LOAD DATA LOCAL INFILE 'data/wind_hourly.csv'
REPLACE INTO TABLE wind_hourly
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(HourUTC, HourDK, PriceArea, CentralPowerMWh, LocalPowerMWh, CommercialPowerMWh,
 LocalPowerSelfConMWh, OffshoreWindLt100MW_MWh, OffshoreWindGe100MW_MWh,
 OnshoreWindLt50kW_MWh, OnshoreWindGe50kW_MWh, HydroPowerMWh, SolarPowerLt10kW_MWh,
 SolarPowerGe10Lt40kW_MWh, SolarPowerGe40kW_MWh, SolarPowerSelfConMWh, UnknownProdMWh,
 ExchangeNO_MWh, ExchangeSE_MWh, ExchangeGE_MWh, ExchangeNL_MWh, ExchangeGB_MWh,
 ExchangeGreatBelt_MWh, GrossConsumptionMWh, GridLossTransmissionMWh,
 GridLossInterconnectorsMWh, GridLossDistributionMWh, PowerToHeatMWh);
SHOW WARNINGS;

-- 09.4 Load the check data.
LOAD DATA LOCAL INFILE 'data/wind_check_hourly.csv'
REPLACE INTO TABLE wind_check_hourly
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(TimeUTC, PriceArea, Version, OffshoreWindPower, OnshoreWindPower,
 SolarPower, SolarPowerSelfCon, GrossCon);
SHOW WARNINGS;

-- 09.5 After loading: count the rows.
SELECT 'wind_hourly' AS table_name, COUNT(*) AS n_rows FROM wind_hourly
UNION ALL
SELECT 'wind_check_hourly', COUNT(*) FROM wind_check_hourly;
-- RESULT: no warnings, 17,472 rows in each table (8,736 hours x 2 areas).
