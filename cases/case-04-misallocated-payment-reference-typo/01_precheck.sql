-- =============================================================================
-- CASE-04 | 01_precheck.sql (READ-ONLY)
-- Change Request: CHG-2026-0414 | Related SwitchDesk NZ Ticket: SD-1103
-- Purpose: Inspect misallocated payment PAY-2026-90014 and both affected accounts.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

PRINT '=== CASE-04 PRECHECK: Misallocated payment detail ===';
SELECT
    p.PaymentId,
    CAST(p.PaymentReference AS VARCHAR(16))     AS PaymentRef,
    CAST(a.AccountNumber AS VARCHAR(10))        AS AllocatedAcct,
    CAST(c.FullName AS NVARCHAR(16))            AS CustomerName,
    p.AmountNzd,
    p.PaymentDate,
    CAST(p.BankRemittanceText AS NVARCHAR(28))  AS BankRemittance
FROM dbo.Payments AS p
INNER JOIN dbo.Accounts AS a  ON a.AccountId = p.AccountId
INNER JOIN dbo.Customers AS c ON c.CustomerId = a.CustomerId
WHERE p.PaymentReference = 'PAY-2026-90014';

PRINT '=== CASE-04 PRECHECK: Balances & dunning status on wrong vs intended account ===';
SELECT
    a.AccountId,
    CAST(a.AccountNumber AS VARCHAR(10))  AS AccountNo,
    CAST(c.FullName AS NVARCHAR(16))      AS CustomerName,
    a.BalanceNzd,
    CAST(a.DunningStatus AS VARCHAR(16))  AS DunningStatus,
    CAST(a.UpdatedBy AS VARCHAR(16))      AS UpdatedBy
FROM dbo.Accounts AS a
INNER JOIN dbo.Customers AS c ON c.CustomerId = a.CustomerId
WHERE a.AccountId IN (10024, 10042)
ORDER BY a.AccountId;

PRINT '=== CASE-04 PRECHECK: Combined balance across both accounts (conservation baseline) ===';
SELECT SUM(BalanceNzd) AS CombinedBalanceNzd
FROM dbo.Accounts
WHERE AccountId IN (10024, 10042);
GO
