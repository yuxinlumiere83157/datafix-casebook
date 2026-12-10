-- =============================================================================
-- CASE-02 | 04_rollback.sql (TRANSACTIONAL BACKOUT WITH ROW-COUNT GUARDS)
-- Change Request: CHG-2026-0412 | Related SwitchDesk NZ Ticket: SD-1059
-- Purpose: Restore voided reads, voided lines, and invoice 7001 total to pre-fix state.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @ActualRows INT = 0;
DECLARE @ErrMsg     NVARCHAR(250);

BEGIN TRY
    BEGIN TRANSACTION;

    -- Step 1: Restore Invoice 7001 total
    UPDATE dbo.Invoices
    SET
        TotalAmountNzd = 453.60,
        UpdatedAt      = '2026-03-02T06:00:00',
        UpdatedBy      = 'billing-job'
    WHERE InvoiceId = 7001
      AND UpdatedBy = 'CHG-2026-0412';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> 1
    BEGIN
        SET @ErrMsg = CONCAT('CASE-02 ROLLBACK GUARD FAILED (Invoices): Expected 1, got ', @ActualRows, '. Rolling back.');
        THROW 50209, @ErrMsg, 1;
    END;

    -- Step 2: Restore duplicate InvoiceLines 8004, 8005
    UPDATE dbo.InvoiceLines
    SET
        LineStatus = 'ACTIVE',
        VoidReason = NULL,
        UpdatedAt  = '2026-03-02T06:00:00',
        UpdatedBy  = 'billing-job'
    WHERE InvoiceLineId IN (8004, 8005)
      AND LineStatus = 'VOIDED'
      AND UpdatedBy = 'CHG-2026-0412';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> 2
    BEGIN
        SET @ErrMsg = CONCAT('CASE-02 ROLLBACK GUARD FAILED (InvoiceLines): Expected 2, got ', @ActualRows, '. Rolling back.');
        THROW 50210, @ErrMsg, 1;
    END;

    -- Step 3: Restore duplicate MeterReads 3003, 3004
    UPDATE dbo.MeterReads
    SET
        ReadStatus = 'ACTIVE',
        VoidReason = NULL,
        UpdatedAt  = '2026-03-01T03:45:00',
        UpdatedBy  = 'mep-loader'
    WHERE MeterReadId IN (3003, 3004)
      AND ReadStatus = 'VOIDED'
      AND UpdatedBy = 'CHG-2026-0412';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> 2
    BEGIN
        SET @ErrMsg = CONCAT('CASE-02 ROLLBACK GUARD FAILED (MeterReads): Expected 2, got ', @ActualRows, '. Rolling back.');
        THROW 50211, @ErrMsg, 1;
    END;

    INSERT INTO dbo.DataFixAuditLog (CaseId, ChangeRequestId, ActionType, AffectedRows, Summary)
    VALUES (
        'CASE-02',
        'CHG-2026-0412',
        'ROLLED_BACK',
        5,
        N'Restored MeterReads (3003, 3004), InvoiceLines (8004, 8005), and INV-2026-0301 total ($453.60) to pre-fix state.'
    );

    COMMIT TRANSACTION;
    PRINT 'CASE-02 ROLLBACK COMMITTED: Reads, lines, and invoice 7001 restored to original state.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
