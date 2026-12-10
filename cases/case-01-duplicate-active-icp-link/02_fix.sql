-- =============================================================================
-- CASE-01 | 02_fix.sql (TRANSACTIONAL DATA FIX WITH ROW-COUNT GUARD)
-- Change Request: CHG-2026-0411 | Related SwitchDesk NZ Ticket: SD-1111
-- Purpose: End-date stale ACTIVE AccountIcpLink (2001) on closed account ACC-10011.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @ExpectedRows INT = 1;
DECLARE @ActualRows   INT = 0;
DECLARE @RemainingDup INT = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Guard precondition: verify the successor ACTIVE link (2002) is in place before ending 2001.
    IF NOT EXISTS (
        SELECT 1
        FROM dbo.AccountIcpLinks AS l
        INNER JOIN dbo.Accounts AS a ON a.AccountId = l.AccountId
        INNER JOIN dbo.Icps AS i     ON i.IcpId = l.IcpId
        WHERE l.AccountIcpLinkId = 2002
          AND i.IcpCode = '9990979009Z2925'
          AND a.AccountNumber = 'ACC-10012'
          AND a.AccountStatus = 'ACTIVE'
          AND l.LinkStatus = 'ACTIVE'
    )
    BEGIN
        THROW 50101, 'CASE-01 ABORT: Active successor link 2002 (ACC-10012) not found for ICP 9990979009Z2925.', 1;
    END;

    -- End-date the stale link on closed account ACC-10011 as of switch-out date 2026-02-28.
    UPDATE l
    SET
        l.EffectiveTo = '2026-02-28',
        l.LinkStatus  = 'ENDED',
        l.UpdatedAt   = '2026-03-18T10:15:00',
        l.UpdatedBy   = 'CHG-2026-0411'
    FROM dbo.AccountIcpLinks AS l
    INNER JOIN dbo.Accounts AS a ON a.AccountId = l.AccountId
    INNER JOIN dbo.Icps AS i     ON i.IcpId = l.IcpId
    WHERE l.AccountIcpLinkId = 2001
      AND i.IcpCode = '9990979009Z2925'
      AND a.AccountNumber = 'ACC-10011'
      AND a.AccountStatus = 'CLOSED'
      AND l.LinkStatus = 'ACTIVE'
      AND l.EffectiveTo IS NULL;

    SET @ActualRows = @@ROWCOUNT;

    IF @ActualRows <> @ExpectedRows
    BEGIN
        DECLARE @ErrMsg NVARCHAR(200) = CONCAT(
            'CASE-01 ROW-COUNT GUARD FAILED: Expected ', @ExpectedRows,
            ' row updated, got ', @ActualRows, '. Rolling back.'
        );
        THROW 50102, @ErrMsg, 1;
    END;

    -- Post-mutation invariant: zero ICPs may have > 1 ACTIVE link.
    SELECT @RemainingDup = COUNT(*)
    FROM (
        SELECT IcpId
        FROM dbo.AccountIcpLinks
        WHERE LinkStatus = 'ACTIVE'
        GROUP BY IcpId
        HAVING COUNT(*) > 1
    ) AS d;

    IF @RemainingDup <> 0
    BEGIN
        THROW 50103, 'CASE-01 INVARIANT FAILED: Duplicate ACTIVE AccountIcpLinks still exist. Rolling back.', 1;
    END;

    INSERT INTO dbo.DataFixAuditLog (CaseId, ChangeRequestId, ActionType, AffectedRows, Summary)
    VALUES (
        'CASE-01',
        'CHG-2026-0411',
        'APPLIED',
        @ActualRows,
        N'End-dated stale AccountIcpLinkId 2001 (ACC-10011) on ICP 9990979009Z2925 to 2026-02-28.'
    );

    COMMIT TRANSACTION;
    PRINT 'CASE-01 FIX COMMITTED: 1 stale AccountIcpLink end-dated (CHG-2026-0411).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
