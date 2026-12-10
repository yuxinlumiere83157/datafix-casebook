-- =============================================================================
-- Automated Post-Fix Assertions: CASE-03
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

IF EXISTS (
    SELECT 1
    FROM dbo.Accounts AS a
    INNER JOIN dbo.Tariffs AS t ON t.TariffCode = a.TariffCode
    WHERE a.AccountStatus = 'ACTIVE'
      AND t.TariffStatus = 'RETIRED'
)
    THROW 51301, 'ASSERT FAIL (CASE-03): ACTIVE account(s) still point to a RETIRED tariff.', 1;

IF (
    SELECT COUNT(*)
    FROM dbo.Accounts
    WHERE AccountId IN (10031, 10032, 10033, 10034, 10035)
      AND TariffCode = 'RES-STD-2026'
      AND BillingStatus = 'READY'
      AND LastBillingError IS NULL
      AND UpdatedBy = 'CHG-2026-0413'
) <> 5
    THROW 51302, 'ASSERT FAIL (CASE-03): Expected 5 remediated accounts on RES-STD-2026 in READY status.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.Accounts
    WHERE AccountId = 10036
      AND AccountStatus = 'CLOSED'
      AND TariffCode = 'RES-STD-2025'
      AND UpdatedBy = 'account-close'
)
    THROW 51303, 'ASSERT FAIL (CASE-03): CLOSED control account ACC-10036 was unexpectedly modified.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.DataFixAuditLog
    WHERE CaseId = 'CASE-03'
      AND ChangeRequestId = 'CHG-2026-0413'
      AND ActionType = 'APPLIED'
      AND AffectedRows = 5
)
    THROW 51304, 'ASSERT FAIL (CASE-03): APPLIED audit log entry missing.', 1;

PRINT 'PASS: CASE-03 post-fix assertions succeeded.';
GO
