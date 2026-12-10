-- =============================================================================
-- Automated Post-Fix Assertions: CASE-01
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

IF EXISTS (
    SELECT 1
    FROM dbo.AccountIcpLinks
    WHERE LinkStatus = 'ACTIVE'
    GROUP BY IcpId
    HAVING COUNT(*) > 1
)
    THROW 51101, 'ASSERT FAIL (CASE-01): Duplicate ACTIVE AccountIcpLinks still exist.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.AccountIcpLinks
    WHERE AccountIcpLinkId = 2001
      AND LinkStatus = 'ENDED'
      AND EffectiveTo = '2026-02-28'
      AND UpdatedBy = 'CHG-2026-0411'
)
    THROW 51102, 'ASSERT FAIL (CASE-01): Link 2001 was not ended on 2026-02-28.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.AccountIcpLinks
    WHERE AccountIcpLinkId = 2002
      AND LinkStatus = 'ACTIVE'
      AND EffectiveTo IS NULL
)
    THROW 51103, 'ASSERT FAIL (CASE-01): Active successor link 2002 was unexpectedly altered.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.DataFixAuditLog
    WHERE CaseId = 'CASE-01'
      AND ChangeRequestId = 'CHG-2026-0411'
      AND ActionType = 'APPLIED'
      AND AffectedRows = 1
)
    THROW 51104, 'ASSERT FAIL (CASE-01): APPLIED audit log entry missing.', 1;

PRINT 'PASS: CASE-01 post-fix assertions succeeded.';
GO
