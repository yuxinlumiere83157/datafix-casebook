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
    p.PaymentReference,
    a.AccountNumber,
    c.FullName,
    p.AmountNzd,
    p.BankRemittanceText,
    p.Notes,
    p.UpdatedBy
FROM dbo.Payments AS p
INNER JOIN dbo.Accounts AS a  ON a.AccountId = p.AccountId
INNER JOIN dbo.Customers AS c ON c.CustomerId = a.CustomerId
WHERE p.PaymentReference = 'PAY-2026-90014';

PRINT '=== CASE-04 POSTCHECK: Reconciled account balances & dunning ===';
SELECT
    a.AccountId,
    a.AccountNumber,
    c.FullName,
    a.BalanceNzd,
    a.DunningStatus,
    a.UpdatedBy
FROM dbo.Accounts AS a
INNER JOIN dbo.Customers AS c ON c.CustomerId = a.CustomerId
WHERE a.AccountId IN (10024, 10042)
ORDER BY a.AccountId;

PRINT '=== CASE-04 POSTCHECK: Combined balance check (expect 0.00) ===';
SELECT SUM(BalanceNzd) AS CombinedBalanceNzd
FROM dbo.Accounts
WHERE AccountId IN (10024, 10042);

PRINT '=== CASE-04 POSTCHECK: Audit log entries ===';
SELECT CaseId, ChangeRequestId, ActionType, AffectedRows, Summary, ExecutedAt
FROM dbo.DataFixAuditLog
WHERE CaseId = 'CASE-04'
ORDER BY AuditId;
GO
