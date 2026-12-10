-- =============================================================================
-- Rimu Energy (ZRMU, Fictional NZ Electricity Retailer)
-- Database Reset Script (100% Synthetic Training / Portfolio Environment)
-- =============================================================================
USE master;
GO

IF DB_ID(N'RimuEnergyBilling') IS NOT NULL
BEGIN
    ALTER DATABASE RimuEnergyBilling SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE RimuEnergyBilling;
END;
GO

CREATE DATABASE RimuEnergyBilling;
GO
