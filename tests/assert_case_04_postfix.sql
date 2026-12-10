-- =============================================================================
-- Automated Post-Fix Assertions: CASE-04
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.Payments
    WHERE PaymentId = 90014
      AND AccountId = 10042
      AND AmountNzd = 285.50
      AND UpdatedBy = 'CHG-2026-0414'
)
    THROW 51401, 'ASSERT FAIL (CASE-04): Payment 90014 not reallocated to Account 10042.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.Accounts
    WHERE AccountId = 10024
      AND BalanceNzd = 0.00
)
    THROW 51402, 'ASSERT FAIL (CASE-04): Wrong-recipient account ACC-10024 balance is not 0.00.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.Accounts
    WHERE AccountId = 10042
      AND BalanceNzd = 0.00
      AND DunningStatus = 'NONE'
)
    THROW 51403, 'ASSERT FAIL (CASE-04): Intended payer ACC-10042 balance is not 0.00 or dunning not cleared.', 1;

IF (SELECT SUM(BalanceNzd) FROM dbo.Accounts WHERE AccountId IN (10024, 10042)) <> 0.00
    THROW 51404, 'ASSERT FAIL (CASE-04): Ledger conservation invariant violated.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.DataFixAuditLog
    WHERE CaseId = 'CASE-04'
      AND ChangeRequestId = 'CHG-2026-0414'
      AND ActionType = 'APPLIED'
      AND AffectedRows = 3
)
    THROW 51405, 'ASSERT FAIL (CASE-04): APPLIED audit log entry missing.', 1;

PRINT 'PASS: CASE-04 post-fix assertions succeeded.';
GO
