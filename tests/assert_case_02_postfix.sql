-- =============================================================================
-- Automated Post-Fix Assertions: CASE-02
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

IF EXISTS (
    SELECT 1
    FROM dbo.MeterReads
    WHERE ReadStatus = 'ACTIVE'
    GROUP BY IcpId, ReadDate, RegisterCode
    HAVING COUNT(*) > 1
)
    THROW 51201, 'ASSERT FAIL (CASE-02): Duplicate ACTIVE meter reads still exist.', 1;

IF (SELECT COUNT(*) FROM dbo.MeterReads WHERE MeterReadId IN (3003, 3004) AND ReadStatus = 'VOIDED') <> 2
    THROW 51202, 'ASSERT FAIL (CASE-02): Duplicate meter reads 3003/3004 not marked VOIDED.', 1;

IF (SELECT COUNT(*) FROM dbo.InvoiceLines WHERE InvoiceLineId IN (8004, 8005) AND LineStatus = 'VOIDED') <> 2
    THROW 51203, 'ASSERT FAIL (CASE-02): Duplicate invoice lines 8004/8005 not marked VOIDED.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.Invoices
    WHERE InvoiceId = 7001
      AND TotalAmountNzd = 252.00
)
    THROW 51204, 'ASSERT FAIL (CASE-02): Invoice 7001 TotalAmountNzd is not 252.00.', 1;

IF EXISTS (
    SELECT inv.InvoiceId
    FROM dbo.Invoices AS inv
    INNER JOIN dbo.InvoiceLines AS il ON il.InvoiceId = inv.InvoiceId
    GROUP BY inv.InvoiceId, inv.TotalAmountNzd
    HAVING inv.TotalAmountNzd <> SUM(CASE WHEN il.LineStatus = 'ACTIVE' THEN il.LineAmountNzd ELSE 0 END)
)
    THROW 51205, 'ASSERT FAIL (CASE-02): Invoice header total does not match sum of ACTIVE lines.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.DataFixAuditLog
    WHERE CaseId = 'CASE-02'
      AND ChangeRequestId = 'CHG-2026-0412'
      AND ActionType = 'APPLIED'
      AND AffectedRows = 5
)
    THROW 51206, 'ASSERT FAIL (CASE-02): APPLIED audit log entry missing.', 1;

PRINT 'PASS: CASE-02 post-fix assertions succeeded.';
GO
