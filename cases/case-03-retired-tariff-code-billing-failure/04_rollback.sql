-- =============================================================================
-- CASE-03 | 04_rollback.sql (TRANSACTIONAL BACKOUT WITH ROW-COUNT GUARD)
-- Change Request: CHG-2026-0413 | Related SwitchDesk NZ Ticket: SD-1094
-- Purpose: Restore accounts 10031-10035 to exact pre-fix tariff and error state.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @ExpectedRows INT = 5;
DECLARE @ActualRows   INT = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Accounts
    SET
        TariffCode       = 'RES-STD-2025',
        BillingStatus    = 'BILLING_FAILED',
        LastBillingError = N'ERR_RETIRED_TARIFF: Tariff RES-STD-2025 retired on 2026-02-28',
        UpdatedAt        = '2026-03-05T02:14:00',
        UpdatedBy        = 'billing-batch'
    WHERE AccountId IN (10031, 10032, 10033, 10034, 10035)
      AND TariffCode = 'RES-STD-2026'
      AND UpdatedBy = 'CHG-2026-0413';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> @ExpectedRows
    BEGIN
        DECLARE @ErrMsg NVARCHAR(250) = CONCAT(
            'CASE-03 ROLLBACK GUARD FAILED: Expected ', @ExpectedRows,
            ' accounts restored, got ', @ActualRows, '. Rolling back.'
        );
        THROW 50309, @ErrMsg, 1;
    END;

    INSERT INTO dbo.DataFixAuditLog (CaseId, ChangeRequestId, ActionType, AffectedRows, Summary)
    VALUES (
        'CASE-03',
        'CHG-2026-0413',
        'ROLLED_BACK',
        @ActualRows,
        N'Restored accounts 10031-10035 to RES-STD-2025 and BILLING_FAILED pre-fix state.'
    );

    COMMIT TRANSACTION;
    PRINT 'CASE-03 ROLLBACK COMMITTED: 5 accounts restored to original pre-fix state.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
