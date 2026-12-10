-- =============================================================================
-- CASE-02 | 02_fix.sql (TRANSACTIONAL DATA FIX WITH ROW-COUNT GUARDS)
-- Change Request: CHG-2026-0412 | Related SwitchDesk NZ Ticket: SD-1059
-- Purpose: Void duplicate reloaded meter reads (3003, 3004), void duplicate
--          invoice lines (8004, 8005), and recalculate DRAFT invoice 7001 total.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @ExpectedDupReads   INT = 2;
DECLARE @ExpectedDupLines   INT = 2;
DECLARE @ExpectedInvoices   INT = 1;
DECLARE @ExpectedTotalNzd   DECIMAL(12,2) = 252.00;
DECLARE @ActualRows         INT = 0;
DECLARE @NewTotalNzd        DECIMAL(12,2);
DECLARE @ErrMsg             NVARCHAR(250);

BEGIN TRY
    BEGIN TRANSACTION;

    -- Safety precondition: invoice must still be DRAFT (never mutate ISSUED/PAID invoices directly).
    IF NOT EXISTS (
        SELECT 1
        FROM dbo.Invoices
        WHERE InvoiceId = 7001
          AND InvoiceNumber = 'INV-2026-0301'
          AND InvoiceStatus = 'DRAFT'
    )
    BEGIN
        THROW 50201, 'CASE-02 ABORT: Invoice INV-2026-0301 is not in DRAFT status. Issue a credit note instead.', 1;
    END;

    -- Step 1: Void the exact 2 duplicate reads from the reload file while preserving originals (3001, 3002).
    UPDATE dbo.MeterReads
    SET
        ReadStatus = 'VOIDED',
        VoidReason = N'CHG-2026-0412: Duplicate EIEP3 reload (EIEP3_ZMP1_20260301_01_RELOAD.csv)',
        UpdatedAt  = '2026-03-18T11:05:00',
        UpdatedBy  = 'CHG-2026-0412'
    WHERE MeterReadId IN (3003, 3004)
      AND IcpId = 503
      AND SourceFileName = 'EIEP3_ZMP1_20260301_01_RELOAD.csv'
      AND ReadStatus = 'ACTIVE';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> @ExpectedDupReads
    BEGIN
        SET @ErrMsg = CONCAT('CASE-02 GUARD FAILED (MeterReads): Expected ', @ExpectedDupReads, ', got ', @ActualRows, '. Rolling back.');
        THROW 50202, @ErrMsg, 1;
    END;

    -- Step 2: Void the exact 2 duplicate invoice lines referencing the voided reads.
    UPDATE dbo.InvoiceLines
    SET
        LineStatus = 'VOIDED',
        VoidReason = N'CHG-2026-0412: Duplicate usage line from voided reload meter reads',
        UpdatedAt  = '2026-03-18T11:05:00',
        UpdatedBy  = 'CHG-2026-0412'
    WHERE InvoiceLineId IN (8004, 8005)
      AND InvoiceId = 7001
      AND MeterReadId IN (3003, 3004)
      AND LineStatus = 'ACTIVE';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> @ExpectedDupLines
    BEGIN
        SET @ErrMsg = CONCAT('CASE-02 GUARD FAILED (InvoiceLines): Expected ', @ExpectedDupLines, ', got ', @ActualRows, '. Rolling back.');
        THROW 50203, @ErrMsg, 1;
    END;

    -- Step 3: Recalculate DRAFT invoice total from remaining ACTIVE lines.
    SELECT @NewTotalNzd = SUM(LineAmountNzd)
    FROM dbo.InvoiceLines
    WHERE InvoiceId = 7001
      AND LineStatus = 'ACTIVE';

    IF @NewTotalNzd <> @ExpectedTotalNzd
    BEGIN
        SET @ErrMsg = CONCAT('CASE-02 INVARIANT FAILED: Recalculated invoice total ', @NewTotalNzd, ' <> expected ', @ExpectedTotalNzd, '. Rolling back.');
        THROW 50204, @ErrMsg, 1;
    END;

    UPDATE dbo.Invoices
    SET
        TotalAmountNzd = @NewTotalNzd,
        UpdatedAt      = '2026-03-18T11:05:00',
        UpdatedBy      = 'CHG-2026-0412'
    WHERE InvoiceId = 7001
      AND InvoiceStatus = 'DRAFT'
      AND TotalAmountNzd = 453.60;

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> @ExpectedInvoices
    BEGIN
        SET @ErrMsg = CONCAT('CASE-02 GUARD FAILED (Invoices): Expected ', @ExpectedInvoices, ', got ', @ActualRows, '. Rolling back.');
        THROW 50205, @ErrMsg, 1;
    END;

    INSERT INTO dbo.DataFixAuditLog (CaseId, ChangeRequestId, ActionType, AffectedRows, Summary)
    VALUES (
        'CASE-02',
        'CHG-2026-0412',
        'APPLIED',
        @ExpectedDupReads + @ExpectedDupLines + @ExpectedInvoices,
        N'Voided 2 duplicate reads (3003, 3004), 2 duplicate lines (8004, 8005), recalculated INV-2026-0301 from $453.60 to $252.00.'
    );

    COMMIT TRANSACTION;
    PRINT 'CASE-02 FIX COMMITTED: 2 reads voided, 2 invoice lines voided, INV-2026-0301 recalculated to $252.00.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
