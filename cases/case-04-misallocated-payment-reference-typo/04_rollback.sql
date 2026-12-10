-- =============================================================================
-- CASE-04 | 04_rollback.sql (TRANSACTIONAL BACKOUT WITH ROW-COUNT GUARDS)
-- Change Request: CHG-2026-0414 | Related SwitchDesk NZ Ticket: SD-1103
-- Purpose: Restore PAY-2026-90014, both account balances, and dunning to pre-fix state.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @ActualRows INT = 0;
DECLARE @ErrMsg     NVARCHAR(250);

BEGIN TRY
    BEGIN TRANSACTION;

    -- Step 1: Restore Payment 90014 to ACC-10024
    UPDATE dbo.Payments
    SET
        AccountId = 10024,
        Notes     = NULL,
        UpdatedAt = '2026-03-14T21:05:00',
        UpdatedBy = 'bank-remit-job'
    WHERE PaymentId = 90014
      AND AccountId = 10042
      AND UpdatedBy = 'CHG-2026-0414';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> 1
    BEGIN
        SET @ErrMsg = CONCAT('CASE-04 ROLLBACK GUARD FAILED (Payments): Expected 1, got ', @ActualRows, '. Rolling back.');
        THROW 50409, @ErrMsg, 1;
    END;

    -- Step 2: Restore ACC-10024 to -$285.50
    UPDATE dbo.Accounts
    SET
        BalanceNzd = -285.50,
        UpdatedAt  = '2026-03-14T21:05:00',
        UpdatedBy  = 'bank-remit-job'
    WHERE AccountId = 10024
      AND UpdatedBy = 'CHG-2026-0414';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> 1
    BEGIN
        SET @ErrMsg = CONCAT('CASE-04 ROLLBACK GUARD FAILED (ACC-10024): Expected 1, got ', @ActualRows, '. Rolling back.');
        THROW 50410, @ErrMsg, 1;
    END;

    -- Step 3: Restore ACC-10042 to +$285.50 and REMINDER_QUEUED
    UPDATE dbo.Accounts
    SET
        BalanceNzd    = 285.50,
        DunningStatus = 'REMINDER_QUEUED',
        UpdatedAt     = '2026-03-15T07:00:00',
        UpdatedBy     = 'dunning-job'
    WHERE AccountId = 10042
      AND UpdatedBy = 'CHG-2026-0414';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> 1
    BEGIN
        SET @ErrMsg = CONCAT('CASE-04 ROLLBACK GUARD FAILED (ACC-10042): Expected 1, got ', @ActualRows, '. Rolling back.');
        THROW 50411, @ErrMsg, 1;
    END;

    INSERT INTO dbo.DataFixAuditLog (CaseId, ChangeRequestId, ActionType, AffectedRows, Summary)
    VALUES (
        'CASE-04',
        'CHG-2026-0414',
        'ROLLED_BACK',
        3,
        N'Restored PAY-2026-90014, ACC-10024 (-$285.50), and ACC-10042 (+$285.50, REMINDER_QUEUED) to pre-fix state.'
    );

    COMMIT TRANSACTION;
    PRINT 'CASE-04 ROLLBACK COMMITTED: Payment and both accounts restored to original state.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
