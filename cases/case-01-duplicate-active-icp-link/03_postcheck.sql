-- =============================================================================
-- CASE-01 | 03_postcheck.sql (READ-ONLY)
-- Change Request: CHG-2026-0411 | Related SwitchDesk NZ Ticket: SD-1111
-- Purpose: Confirm zero duplicate ACTIVE links and single active link on ICP 501.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

PRINT '=== CASE-01 POSTCHECK: Duplicate ACTIVE ICP links remaining (expect 0) ===';
SELECT COUNT(*) AS DuplicateActiveIcpCount
FROM (
    SELECT IcpId
    FROM dbo.AccountIcpLinks
    WHERE LinkStatus = 'ACTIVE'
    GROUP BY IcpId
    HAVING COUNT(*) > 1
) AS d;

PRINT '=== CASE-01 POSTCHECK: Final link state for ICP 9990979009Z2925 ===';
SELECT
    l.AccountIcpLinkId,
    i.IcpCode,
    a.AccountNumber,
    a.AccountStatus,
    l.EffectiveFrom,
    l.EffectiveTo,
    l.LinkStatus,
    l.UpdatedAt,
    l.UpdatedBy
FROM dbo.AccountIcpLinks AS l
INNER JOIN dbo.Icps AS i     ON i.IcpId = l.IcpId
INNER JOIN dbo.Accounts AS a ON a.AccountId = l.AccountId
WHERE i.IcpCode = '9990979009Z2925'
ORDER BY l.EffectiveFrom, l.AccountIcpLinkId;

PRINT '=== CASE-01 POSTCHECK: Audit log entries ===';
SELECT CaseId, ChangeRequestId, ActionType, AffectedRows, Summary, ExecutedAt
FROM dbo.DataFixAuditLog
WHERE CaseId = 'CASE-01'
ORDER BY AuditId;
GO
