-- =============================================================================
-- CASE-02 | 03_postcheck.sql (READ-ONLY)
-- Change Request: CHG-2026-0412 | Related SwitchDesk NZ Ticket: SD-1059
-- Purpose: Confirm zero duplicate ACTIVE reads and exact invoice reconciliation.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

PRINT '=== CASE-02 POSTCHECK: Duplicate ACTIVE meter reads remaining (expect 0) ===';
SELECT COUNT(*) AS DuplicateActiveReadGroups
FROM (
    SELECT IcpId, ReadDate, RegisterCode
    FROM dbo.MeterReads
    WHERE ReadStatus = 'ACTIVE'
    GROUP BY IcpId, ReadDate, RegisterCode
    HAVING COUNT(*) > 1
) AS d;

PRINT '=== CASE-02 POSTCHECK: ACTIVE invoice lines pointing to VOIDED reads (expect 0) ===';
SELECT COUNT(*) AS OrphanedActiveLines
FROM dbo.InvoiceLines AS il
INNER JOIN dbo.MeterReads AS r ON r.MeterReadId = il.MeterReadId
WHERE il.LineStatus = 'ACTIVE'
  AND r.ReadStatus = 'VOIDED';

PRINT '=== CASE-02 POSTCHECK: Invoice header vs ACTIVE lines reconciliation ===';
SELECT
    inv.InvoiceNumber,
    inv.InvoiceStatus,
    inv.TotalAmountNzd AS StoredTotalNzd,
    SUM(CASE WHEN il.LineStatus = 'ACTIVE' THEN il.LineAmountNzd ELSE 0 END) AS ActiveLinesSumNzd,
    inv.TotalAmountNzd - SUM(CASE WHEN il.LineStatus = 'ACTIVE' THEN il.LineAmountNzd ELSE 0 END) AS VarianceNzd
FROM dbo.Invoices AS inv
INNER JOIN dbo.InvoiceLines AS il ON il.InvoiceId = inv.InvoiceId
GROUP BY inv.InvoiceNumber, inv.InvoiceStatus, inv.TotalAmountNzd
ORDER BY inv.InvoiceNumber;

PRINT '=== CASE-02 POSTCHECK: Audit log entries ===';
SELECT CaseId, ChangeRequestId, ActionType, AffectedRows, Summary, ExecutedAt
FROM dbo.DataFixAuditLog
WHERE CaseId = 'CASE-02'
ORDER BY AuditId;
GO
