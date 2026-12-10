-- =============================================================================
-- CASE-04 | 03_postcheck.sql (READ-ONLY)
-- Change Request: CHG-2026-0414 | Related SwitchDesk NZ Ticket: SD-1103
-- Purpose: Verify PAY-2026-90014 allocation, reconciled balances, and cleared dunning.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

PRINT '=== CASE-04 POSTCHECK: Reallocated payment detail ===';
SELECT
    p.PaymentId,
    CAST(p.PaymentReference AS VARCHAR(16))     AS PaymentRef,
    CAST(a.AccountNumber AS VARCHAR(10))        AS AccountNo,
    CAST(c.FullName AS NVARCHAR(16))            AS CustomerName,
    p.AmountNzd,
    CAST(p.BankRemittanceText AS NVARCHAR(28))  AS BankRemittance,
    CAST(p.UpdatedBy AS VARCHAR(15))            AS UpdatedBy
FROM dbo.Payments AS p
INNER JOIN dbo.Accounts AS a  ON a.AccountId = p.AccountId
INNER JOIN dbo.Customers AS c ON c.CustomerId = a.CustomerId
WHERE p.PaymentReference = 'PAY-2026-90014';

PRINT '=== CASE-04 POSTCHECK: Reconciled account balances & dunning ===';
SELECT
    a.AccountId,
    CAST(a.AccountNumber AS VARCHAR(10))  AS AccountNo,
    CAST(c.FullName AS NVARCHAR(16))      AS CustomerName,
    a.BalanceNzd,
    CAST(a.DunningStatus AS VARCHAR(16))  AS DunningStatus,
    CAST(a.UpdatedBy AS VARCHAR(15))      AS UpdatedBy
FROM dbo.Accounts AS a
INNER JOIN dbo.Customers AS c ON c.CustomerId = a.CustomerId
WHERE a.AccountId IN (10024, 10042)
ORDER BY a.AccountId;

PRINT '=== CASE-04 POSTCHECK: Combined balance check (expect 0.00) ===';
SELECT SUM(BalanceNzd) AS CombinedBalanceNzd
FROM dbo.Accounts
WHERE AccountId IN (10024, 10042);

PRINT '=== CASE-04 POSTCHECK: Audit log entries ===';
SELECT
    CAST(CaseId AS VARCHAR(10))           AS CaseId,
    CAST(ChangeRequestId AS VARCHAR(15))  AS ChangeId,
    CAST(ActionType AS VARCHAR(12))       AS ActionType,
    AffectedRows,
    ExecutedAt
FROM dbo.DataFixAuditLog
WHERE CaseId = 'CASE-04'
ORDER BY AuditId;
GO
