-- =============================================================================
-- CASE-04 | 02_fix.sql (TRANSACTIONAL LEDGER REALLOCATION WITH GUARDS)
-- Change Request: CHG-2026-0414 | Related SwitchDesk NZ Ticket: SD-1103
-- Purpose: Reallocate PAY-2026-90014 ($285.50) from ACC-10024 to ACC-10042,
--          adjust both balances atomically, clear dunning, and assert zero net drift.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @PaymentId       INT           = 90014;
DECLARE @WrongAccountId  INT           = 10024;
DECLARE @TargetAccountId INT           = 10042;
DECLARE @PaymentAmount   DECIMAL(12,2) = 285.50;
DECLARE @CombinedBefore  DECIMAL(12,2);
DECLARE @CombinedAfter   DECIMAL(12,2);
DECLARE @ActualRows      INT = 0;
DECLARE @ErrMsg          NVARCHAR(250);

BEGIN TRY
    BEGIN TRANSACTION;

    -- Capture combined balance before transfer for conservation-of-funds check.
    SELECT @CombinedBefore = SUM(BalanceNzd)
    FROM dbo.Accounts
    WHERE AccountId IN (@WrongAccountId, @TargetAccountId);

    -- Step 1: Reassign Payment 90014 from ACC-10024 to ACC-10042.
    UPDATE dbo.Payments
    SET
        AccountId = @TargetAccountId,
        Notes     = N'CHG-2026-0414: Reallocated from ACC-10024 to ACC-10042 (reference typo 10024 -> 10042)',
        UpdatedAt = '2026-03-18T13:20:00',
        UpdatedBy = 'CHG-2026-0414'
    WHERE PaymentId = @PaymentId
      AND PaymentReference = 'PAY-2026-90014'
      AND AccountId = @WrongAccountId
      AND AmountNzd = @PaymentAmount;

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> 1
    BEGIN
        SET @ErrMsg = CONCAT('CASE-04 GUARD FAILED (Payments): Expected 1 row reassigned, got ', @ActualRows, '. Rolling back.');
        THROW 50401, @ErrMsg, 1;
    END;

    -- Step 2: Reverse the erroneous -$285.50 credit on ACC-10024.
    UPDATE dbo.Accounts
    SET
        BalanceNzd = BalanceNzd + @PaymentAmount,
        UpdatedAt  = '2026-03-18T13:20:00',
        UpdatedBy  = 'CHG-2026-0414'
    WHERE AccountId = @WrongAccountId
      AND BalanceNzd = -285.50;

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> 1
    BEGIN
        SET @ErrMsg = CONCAT('CASE-04 GUARD FAILED (Wrong Account ACC-10024): Expected 1 row updated, got ', @ActualRows, '. Rolling back.');
        THROW 50402, @ErrMsg, 1;
    END;

    -- Step 3: Apply the $285.50 payment to ACC-10042 and clear queued dunning reminder.
    UPDATE dbo.Accounts
    SET
        BalanceNzd    = BalanceNzd - @PaymentAmount,
        DunningStatus = 'NONE',
        UpdatedAt     = '2026-03-18T13:20:00',
        UpdatedBy     = 'CHG-2026-0414'
    WHERE AccountId = @TargetAccountId
      AND BalanceNzd = 285.50
      AND DunningStatus = 'REMINDER_QUEUED';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> 1
    BEGIN
        SET @ErrMsg = CONCAT('CASE-04 GUARD FAILED (Target Account ACC-10042): Expected 1 row updated, got ', @ActualRows, '. Rolling back.');
        THROW 50403, @ErrMsg, 1;
    END;

    -- Conservation-of-funds invariant: net combined ledger balance must not change.
    SELECT @CombinedAfter = SUM(BalanceNzd)
    FROM dbo.Accounts
    WHERE AccountId IN (@WrongAccountId, @TargetAccountId);

    IF @CombinedAfter <> @CombinedBefore
    BEGIN
        SET @ErrMsg = CONCAT('CASE-04 LEDGER INVARIANT FAILED: Combined balance drifted from ', @CombinedBefore, ' to ', @CombinedAfter, '. Rolling back.');
        THROW 50404, @ErrMsg, 1;
    END;

    INSERT INTO dbo.DataFixAuditLog (CaseId, ChangeRequestId, ActionType, AffectedRows, Summary)
    VALUES (
        'CASE-04',
        'CHG-2026-0414',
        'APPLIED',
        3,
        N'Reallocated PAY-2026-90014 ($285.50) from ACC-10024 to ACC-10042, reconciled both balances to $0.00, cleared dunning.'
    );

    COMMIT TRANSACTION;
    PRINT 'CASE-04 FIX COMMITTED: PAY-2026-90014 ($285.50) reallocated to ACC-10042; balances reconciled ($0.00 drift).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
