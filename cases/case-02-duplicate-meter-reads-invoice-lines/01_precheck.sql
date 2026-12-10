-- =============================================================================
-- CASE-02 | 01_precheck.sql (READ-ONLY)
-- Change Request: CHG-2026-0412 | Related SwitchDesk NZ Ticket: SD-1059
-- Purpose: Inspect duplicate ACTIVE meter reads and duplicate draft invoice lines.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

PRINT '=== CASE-02 PRECHECK: Duplicate ACTIVE meter reads by (IcpId, ReadDate, RegisterCode) ===';
SELECT
    i.IcpCode,
    r.ReadDate,
    r.RegisterCode,
    r.KwhValue,
    COUNT(*) AS ActiveReadCount
FROM dbo.MeterReads AS r
INNER JOIN dbo.Icps AS i ON i.IcpId = r.IcpId
WHERE r.ReadStatus = 'ACTIVE'
GROUP BY i.IcpCode, r.ReadDate, r.RegisterCode, r.KwhValue
HAVING COUNT(*) > 1;

PRINT '=== CASE-02 PRECHECK: Candidate duplicate MeterReads from _RELOAD file ===';
SELECT
    r.MeterReadId,
    i.IcpCode,
    r.ReadDate,
    r.RegisterCode,
    r.KwhValue,
    r.SourceFileName,
    r.ReadStatus,
    r.LoadedAt
FROM dbo.MeterReads AS r
INNER JOIN dbo.Icps AS i ON i.IcpId = r.IcpId
WHERE i.IcpCode = '9990567221Z1D76'
ORDER BY r.ReadDate, r.MeterReadId;

PRINT '=== CASE-02 PRECHECK: Draft Invoice INV-2026-0301 header & lines ===';
SELECT
    inv.InvoiceId,
    inv.InvoiceNumber,
    inv.InvoiceStatus,
    inv.TotalAmountNzd AS StoredTotalNzd,
    SUM(CASE WHEN il.LineStatus = 'ACTIVE' THEN il.LineAmountNzd ELSE 0 END) AS ActiveLinesSumNzd
FROM dbo.Invoices AS inv
INNER JOIN dbo.InvoiceLines AS il ON il.InvoiceId = inv.InvoiceId
WHERE inv.InvoiceNumber = 'INV-2026-0301'
GROUP BY inv.InvoiceId, inv.InvoiceNumber, inv.InvoiceStatus, inv.TotalAmountNzd;

SELECT
    il.InvoiceLineId,
    il.MeterReadId,
    r.SourceFileName,
    il.ChargeType,
    il.Description,
    il.Quantity,
    il.UnitRateNzd,
    il.LineAmountNzd,
    il.LineStatus
FROM dbo.InvoiceLines AS il
LEFT JOIN dbo.MeterReads AS r ON r.MeterReadId = il.MeterReadId
WHERE il.InvoiceId = 7001
ORDER BY il.InvoiceLineId;
GO
