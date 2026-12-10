-- =============================================================================
-- CASE-03 | 03_postcheck.sql (READ-ONLY)
-- Change Request: CHG-2026-0413 | Related SwitchDesk NZ Ticket: SD-1094
-- Purpose: Confirm zero ACTIVE accounts remain on RETIRED tariffs and CLOSED
--          historical accounts remain intact.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

PRINT '=== CASE-03 POSTCHECK: ACTIVE accounts still on RETIRED tariffs (expect 0) ===';
SELECT COUNT(*) AS ActiveAccountsOnRetiredTariff
FROM dbo.Accounts AS a
INNER JOIN dbo.Tariffs AS t ON t.TariffCode = a.TariffCode
WHERE a.AccountStatus = 'ACTIVE'
  AND t.TariffStatus = 'RETIRED';

PRINT '=== CASE-03 POSTCHECK: Remediated batch + excluded CLOSED control account ===';
SELECT
    a.AccountId,
    a.AccountNumber,
    a.AccountStatus,
    a.TariffCode,
    t.TariffStatus,
    a.BillingStatus,
    a.LastBillingError,
    a.UpdatedBy
FROM dbo.Accounts AS a
INNER JOIN dbo.Tariffs AS t ON t.TariffCode = a.TariffCode
WHERE a.AccountId IN (10031, 10032, 10033, 10034, 10035, 10036)
ORDER BY a.AccountId;

PRINT '=== CASE-03 POSTCHECK: Audit log entries ===';
SELECT CaseId, ChangeRequestId, ActionType, AffectedRows, Summary, ExecutedAt
FROM dbo.DataFixAuditLog
WHERE CaseId = 'CASE-03'
ORDER BY AuditId;
GO
