# Change Request: `CHG-2026-0413` — Remap Active Accounts From Retired Tariff Code

## Metadata

| Field | Value |
| :--- | :--- |
| **Change ID** | `CHG-2026-0413` |
| **Change Type** | Expedited Standard Data Fix |
| **Linked Ticket** | SwitchDesk NZ `SD-1094` (P2 High, 8h SLA — 1 Medically Dependent Consumer in batch) |
| **Related KB** | `KB-105`, `KB-106` |
| **Target Database** | `RimuEnergyBilling` (SQL Server 2022) |
| **Requested By** | L2 Application Support |
| **Peer Reviewer** | L3 Pricing & Billing Engineer |
| **Change Approver** | Billing Operations Manager |
| **Execution Window** | 2026-03-18 12:00–12:30 NZDT (prior to retry billing run) |

## Summary & Business Justification

Following the `2026-03-01` price change (`RES-STD-2025` -> `RES-STD-2026`), a batch migration timeout left 5 active residential accounts (`ACC-10031`..`ACC-10035`) pointing to retired tariff `RES-STD-2025`, causing nightly billing to fail with `ERR_RETIRED_TARIFF`. Remapping these 5 active accounts unblocks invoicing before multi-month charges accumulate (including for MDC customer `ACC-10032`).

## Risk Assessment

- **Risk Level:** Low–Medium (affects pricing assignment on 5 active accounts)
- **Blast Radius:** Exactly 5 rows in `dbo.Accounts` (`10031`–`10035`), plus 1 audit row. Historical closed account `ACC-10036` is explicitly excluded by `AccountStatus = 'ACTIVE'` and ID allowlist.
- **Safeguards:**
  - Validates `dbo.Tariffs` replacement mapping (`RES-STD-2025` `RETIRED` -> `RES-STD-2026` `ACTIVE`) before updating.
  - Explicit transaction with `SET XACT_ABORT ON`.
  - Strict `@@ROWCOUNT = 5` guard rolls back automatically on any mismatch.
  - Post-mutation invariant verifies zero `ACTIVE` accounts remain on any `RETIRED` tariff.

## Pre-Production Test Evidence

- Verified in SQL Server 2022 container (`make case-03` and `make test`):
  - `01_precheck.sql` returned exactly 5 `ACTIVE` accounts failing billing and confirmed `ACC-10036` (`CLOSED`) is excluded.
  - `02_fix.sql` committed cleanly (`5` rows updated).
  - `03_postcheck.sql` confirmed `ActiveAccountsOnRetiredTariff = 0`, all 5 target accounts `READY` on `RES-STD-2026`, and `ACC-10036` unchanged on `RES-STD-2025`.
  - Repeat run of `02_fix.sql` tripped `THROW 50302` and rolled back cleanly.
  - `04_rollback.sql` restored all 9 business tables with zero diff against pre-fix snapshot.

## Implementation Plan

1. Run `01_precheck.sql` and confirm `ExpectedRowsToUpdate = 5` and replacement tariff `RES-STD-2026` is `ACTIVE`.
2. Execute `02_fix.sql` and confirm `CASE-03 FIX COMMITTED`.
3. Run `03_postcheck.sql` and trigger billing retry for `ACC-10031`–`ACC-10035`.
4. Escalate to L3 Pricing Engineering to add idempotent checkpointing to future tariff-migration batches.

## Backout Plan

1. Pause retry billing for `ACC-10031`–`ACC-10035`.
2. Execute `04_rollback.sql` to restore tariff `RES-STD-2025`, `BILLING_FAILED`, and original `LastBillingError`.
3. Re-run `01_precheck.sql` to confirm exact restoration.

## Approval Sign-Off

| Role | Name | Decision | Date (NZDT) |
| :--- | :--- | :---: | :--- |
| **Peer Reviewer (L3 Pricing)** | _T. Henderson (Synthetic)_ | Approved | 2026-03-18 |
| **Change Approver (Billing Mgr)** | _K. Ngata (Synthetic)_ | Approved | 2026-03-18 |
| **Implementer (L2 Support)** | _R. Huang_ | Executed | 2026-03-18 |
