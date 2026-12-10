-- =============================================================================
-- CASE-03 | 02_fix.sql (TRANSACTIONAL DATA FIX WITH ROW-COUNT GUARD)
-- Change Request: CHG-2026-0413 | Related SwitchDesk NZ Ticket: SD-1094
-- Purpose: Re-point 5 ACTIVE BILLING_FAILED accounts from retired RES-STD-2025
--          to active replacement RES-STD-2026 and reset BillingStatus to READY.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @ExpectedRows      INT = 5;
DECLARE @ActualRows        INT = 0;
DECLARE @RemainingRetired  INT = 0;
DECLARE @ErrMsg            NVARCHAR(250);

BEGIN TRY
    BEGIN TRANSACTION;

    -- Safety precondition: confirm RES-STD-2025 is RETIRED and maps to ACTIVE RES-STD-2026.
    IF NOT EXISTS (
        SELECT 1
        FROM dbo.Tariffs AS old_t
        INNER JOIN dbo.Tariffs AS new_t ON new_t.TariffCode = old_t.ReplacementTariffCode
        WHERE old_t.TariffCode = 'RES-STD-2025'
          AND old_t.TariffStatus = 'RETIRED'
          AND new_t.TariffCode = 'RES-STD-2026'
          AND new_t.TariffStatus = 'ACTIVE'
    )
    BEGIN
        THROW 50301, 'CASE-03 ABORT: Tariff replacement mapping RES-STD-2025 -> RES-STD-2026 (ACTIVE) is invalid.', 1;
    END;

    -- Migrate the exact 5 ACTIVE failing accounts; CLOSED accounts (e.g. ACC-10036) are never touched.
    UPDATE dbo.Accounts
    SET
        TariffCode       = 'RES-STD-2026',
        BillingStatus    = 'READY',
        LastBillingError = NULL,
        UpdatedAt        = '2026-03-18T12:10:00',
        UpdatedBy        = 'CHG-2026-0413'
    WHERE AccountId IN (10031, 10032, 10033, 10034, 10035)
      AND AccountStatus = 'ACTIVE'
      AND TariffCode = 'RES-STD-2025'
      AND BillingStatus = 'BILLING_FAILED';

    SET @ActualRows = @@ROWCOUNT;
    IF @ActualRows <> @ExpectedRows
    BEGIN
        SET @ErrMsg = CONCAT('CASE-03 ROW-COUNT GUARD FAILED: Expected ', @ExpectedRows, ' accounts updated, got ', @ActualRows, '. Rolling back.');
        THROW 50302, @ErrMsg, 1;
    END;

    -- Post-mutation invariant: zero ACTIVE accounts may still point to any RETIRED tariff.
    SELECT @RemainingRetired = COUNT(*)
    FROM dbo.Accounts AS a
    INNER JOIN dbo.Tariffs AS t ON t.TariffCode = a.TariffCode
    WHERE a.AccountStatus = 'ACTIVE'
      AND t.TariffStatus = 'RETIRED';

    IF @RemainingRetired <> 0
    BEGIN
        SET @ErrMsg = CONCAT('CASE-03 INVARIANT FAILED: ', @RemainingRetired, ' ACTIVE accounts still reference a RETIRED tariff. Rolling back.');
        THROW 50303, @ErrMsg, 1;
    END;

    INSERT INTO dbo.DataFixAuditLog (CaseId, ChangeRequestId, ActionType, AffectedRows, Summary)
    VALUES (
        'CASE-03',
        'CHG-2026-0413',
        'APPLIED',
        @ActualRows,
        N'Migrated 5 ACTIVE accounts (10031-10035) from retired RES-STD-2025 to RES-STD-2026 and reset BillingStatus to READY.'
    );

    COMMIT TRANSACTION;
    PRINT 'CASE-03 FIX COMMITTED: 5 active accounts migrated to RES-STD-2026 and queued for billing.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
