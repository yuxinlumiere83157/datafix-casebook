# Change Request: `CHG-2026-0414` — Reallocate Misapplied Payment Due to Reference Typo

## Metadata

| Field | Value |
| :--- | :--- |
| **Change ID** | `CHG-2026-0414` |
| **Change Type** | Expedited Financial Data Fix |
| **Linked Ticket** | SwitchDesk NZ `SD-1103` (P2 High, 8h SLA — dunning reminder queued) |
| **Related KB** | `KB-105` |
| **Target Database** | `RimuEnergyBilling` (SQL Server 2022) |
| **Requested By** | L2 Application Support |
| **Peer Reviewer** | Senior Billing DBA / Finance Ops |
| **Change Approver** | Finance Reconciliation Lead |
| **Execution Window** | 2026-03-18 13:15–13:45 NZDT (before 17:00 dunning dispatch) |

## Summary & Business Justification

Customer Tama Kauri (`ACC-10042`) paid `$285.50 NZD` (`PAY-2026-90014`) but mistyped his account reference as `10024` (`BILL PAY 10024 - T. KAURI`). Automated remittance matching credited Aroha Patel (`ACC-10024`), leaving `ACC-10042` overdue with `DunningStatus = 'REMINDER_QUEUED'`. Bank receipt confirmation has been verified by L1/Finance. Reallocating the payment atomically reconciles both accounts and stops an erroneous collection notice.

## Risk Assessment

- **Risk Level:** Medium–High (financial ledger movement across two customer accounts)
- **Blast Radius:** 1 row in `dbo.Payments` (`PaymentId = 90014`) and 2 rows in `dbo.Accounts` (`10024`, `10042`), plus 1 audit row.
- **Safeguards:**
  - Single atomic transaction with `SET XACT_ABORT ON`.
  - Exact expected balances (`-285.50` and `+285.50`) and payment amount (`285.50`) enforced in `WHERE` predicates.
  - Per-statement `@@ROWCOUNT = 1` guard on all 3 updates.
  - Conservation-of-funds invariant asserts combined ledger balance (`$0.00`) is unchanged before commit.

## Pre-Production Test Evidence

- Verified in SQL Server 2022 container (`make case-04` and `make test`):
  - `01_precheck.sql` confirmed `PAY-2026-90014` (`BILL PAY 10024 - T. KAURI`) was posted to `ACC-10024` (`Aroha Patel`) with `CombinedBalanceNzd = 0.00`.
  - `02_fix.sql` committed atomically (3 rows updated, `$0.00` ledger drift).
  - `03_postcheck.sql` confirmed `PAY-2026-90014` belongs to `ACC-10042`, both accounts balance to `$0.00`, and `DunningStatus = 'NONE'`.
  - Repeat run of `02_fix.sql` tripped `THROW 50401` and rolled back cleanly.
  - `04_rollback.sql` restored all 9 business tables with zero diff against pre-fix snapshot.

## Implementation Plan

1. Verify customer bank receipt and Finance Ops sign-off on ticket `SD-1103`.
2. Run `01_precheck.sql` and confirm `ACC-10024 = -285.50`, `ACC-10042 = +285.50`, and `PAY-2026-90014 = 285.50`.
3. Execute `02_fix.sql` and confirm `CASE-04 FIX COMMITTED`.
4. Run `03_postcheck.sql`, attach output to `SD-1103`, and send reconciliation confirmation to Finance Ops.
5. Raise follow-up enhancement with L3 Payments Team to flag surname/reference mismatches into the suspense ledger before auto-allocation.

## Backout Plan

1. Execute `04_rollback.sql` to return `PAY-2026-90014` to `ACC-10024` and restore both balances and dunning status.
2. Re-run `01_precheck.sql` to verify restoration and notify Finance Reconciliation Lead immediately.

## Approval Sign-Off

| Role | Name | Decision | Date (NZDT) |
| :--- | :--- | :---: | :--- |
| **Peer Reviewer (L3 DBA)** | _S. Patel (Synthetic)_ | Approved | 2026-03-18 |
| **Change Approver (Finance Lead)** | _L. Wiremu (Synthetic)_ | Approved | 2026-03-18 |
| **Implementer (L2 Support)** | _R. Huang_ | Executed | 2026-03-18 |
