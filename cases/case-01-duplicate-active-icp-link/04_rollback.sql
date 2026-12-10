-- =============================================================================
-- CASE-01 | 04_rollback.sql (TRANSACTIONAL BACKOUT WITH ROW-COUNT GUARD)
-- Change Request: CHG-2026-0411 | Related SwitchDesk NZ Ticket: SD-1111
-- Purpose: Restore AccountIcpLinkId 2001 to its exact pre-fix state.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @ExpectedRows INT = 1;
DECLARE @ActualRows   INT = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.AccountIcpLinks
    SET
        EffectiveTo = NULL,
        LinkStatus  = 'ACTIVE',
        UpdatedAt   = '2024-05-10T09:05:00',
        UpdatedBy   = 'switch-job'
    WHERE AccountIcpLinkId = 2001
      AND LinkStatus = 'ENDED'
      AND UpdatedBy = 'CHG-2026-0411';

    SET @ActualRows = @@ROWCOUNT;

    IF @ActualRows <> @ExpectedRows
    BEGIN
        DECLARE @ErrMsg NVARCHAR(200) = CONCAT(
            'CASE-01 ROLLBACK GUARD FAILED: Expected ', @ExpectedRows,
            ' row restored, got ', @ActualRows, '. Rolling back.'
        );
        THROW 50109, @ErrMsg, 1;
    END;

    INSERT INTO dbo.DataFixAuditLog (CaseId, ChangeRequestId, ActionType, AffectedRows, Summary)
    VALUES (
        'CASE-01',
        'CHG-2026-0411',
        'ROLLED_BACK',
        @ActualRows,
        N'Restored AccountIcpLinkId 2001 on ICP 9990979009Z2925 to pre-fix state.'
    );

    COMMIT TRANSACTION;
    PRINT 'CASE-01 ROLLBACK COMMITTED: AccountIcpLinkId 2001 restored to original state.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
