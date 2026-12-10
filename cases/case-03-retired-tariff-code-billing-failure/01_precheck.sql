-- =============================================================================
-- CASE-03 | 01_precheck.sql (READ-ONLY)
-- Change Request: CHG-2026-0413 | Related SwitchDesk NZ Ticket: SD-1094
-- Purpose: Identify ACTIVE accounts failing billing due to retired tariff code
--          and verify CLOSED historical accounts are excluded.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

PRINT '=== CASE-03 PRECHECK: Retired tariff and active replacement mapping ===';
SELECT
    old_t.TariffCode            AS RetiredTariffCode,
    old_t.TariffStatus          AS RetiredStatus,
    old_t.EffectiveTo           AS RetiredEffectiveTo,
    new_t.TariffCode            AS ReplacementTariffCode,
    new_t.TariffStatus          AS ReplacementStatus,
    new_t.EffectiveFrom         AS ReplacementEffectiveFrom
FROM dbo.Tariffs AS old_t
LEFT JOIN dbo.Tariffs AS new_t ON new_t.TariffCode = old_t.ReplacementTariffCode
WHERE old_t.TariffCode = 'RES-STD-2025';

PRINT '=== CASE-03 PRECHECK: ACTIVE accounts on RETIRED tariff (expect 5) ===';
SELECT
    a.AccountId,
    a.AccountNumber,
    c.FullName,
    c.IsMedicallyDependent,
    a.AccountStatus,
    a.TariffCode,
    a.BillingStatus,
    a.LastBillingError
FROM dbo.Accounts AS a
INNER JOIN dbo.Customers AS c ON c.CustomerId = a.CustomerId
INNER JOIN dbo.Tariffs AS t   ON t.TariffCode = a.TariffCode
WHERE a.AccountStatus = 'ACTIVE'
  AND t.TariffStatus = 'RETIRED'
ORDER BY a.AccountId;

PRINT '=== CASE-03 PRECHECK: CLOSED historical accounts on RETIRED tariff (excluded from fix) ===';
SELECT
    a.AccountId,
    a.AccountNumber,
    a.AccountStatus,
    a.TariffCode,
    a.BillingStatus
FROM dbo.Accounts AS a
INNER JOIN dbo.Tariffs AS t ON t.TariffCode = a.TariffCode
WHERE a.AccountStatus = 'CLOSED'
  AND t.TariffStatus = 'RETIRED'
ORDER BY a.AccountId;

PRINT '=== CASE-03 PRECHECK: Target row count (must be 5) ===';
SELECT COUNT(*) AS ExpectedRowsToUpdate
FROM dbo.Accounts AS a
WHERE a.AccountId IN (10031, 10032, 10033, 10034, 10035)
  AND a.AccountStatus = 'ACTIVE'
  AND a.TariffCode = 'RES-STD-2025'
  AND a.BillingStatus = 'BILLING_FAILED';
GO
