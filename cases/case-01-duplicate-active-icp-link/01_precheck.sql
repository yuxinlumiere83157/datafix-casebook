-- =============================================================================
-- CASE-01 | 01_precheck.sql (READ-ONLY)
-- Change Request: CHG-2026-0411 | Related SwitchDesk NZ Ticket: SD-1111
-- Purpose: Identify ICPs with > 1 ACTIVE AccountIcpLink and inspect target rows.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

PRINT '=== CASE-01 PRECHECK: ICPs with duplicate ACTIVE links ===';
SELECT
    i.IcpId,
    i.IcpCode,
    COUNT(*) AS ActiveLinkCount
FROM dbo.AccountIcpLinks AS l
INNER JOIN dbo.Icps AS i ON i.IcpId = l.IcpId
WHERE l.LinkStatus = 'ACTIVE'
GROUP BY i.IcpId, i.IcpCode
HAVING COUNT(*) > 1;

PRINT '=== CASE-01 PRECHECK: Link detail for affected ICP 9990979009Z2925 ===';
SELECT
    l.AccountIcpLinkId,
    i.IcpCode,
    a.AccountId,
    a.AccountNumber,
    c.FullName,
    a.AccountStatus,
    l.EffectiveFrom,
    l.EffectiveTo,
    l.LinkStatus,
    l.UpdatedAt,
    l.UpdatedBy
FROM dbo.AccountIcpLinks AS l
INNER JOIN dbo.Icps AS i      ON i.IcpId = l.IcpId
INNER JOIN dbo.Accounts AS a  ON a.AccountId = l.AccountId
INNER JOIN dbo.Customers AS c ON c.CustomerId = a.CustomerId
WHERE i.IcpCode = '9990979009Z2925'
ORDER BY l.EffectiveFrom, l.AccountIcpLinkId;

PRINT '=== CASE-01 PRECHECK: Expected candidate rows for end-dating (must be 1) ===';
SELECT COUNT(*) AS ExpectedRowsToUpdate
FROM dbo.AccountIcpLinks AS l
INNER JOIN dbo.Accounts AS a ON a.AccountId = l.AccountId
INNER JOIN dbo.Icps AS i     ON i.IcpId = l.IcpId
WHERE l.AccountIcpLinkId = 2001
  AND i.IcpCode = '9990979009Z2925'
  AND a.AccountNumber = 'ACC-10011'
  AND a.AccountStatus = 'CLOSED'
  AND l.LinkStatus = 'ACTIVE'
  AND l.EffectiveTo IS NULL;
GO
