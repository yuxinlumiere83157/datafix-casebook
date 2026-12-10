# Case 03 — Active Accounts Pointing to Retired Tariff Code After Price Change

> **Synthetic data notice:** All customer names, accounts, ICPs, tariffs, and billing errors belong to the fictional NZ electricity retailer **Rimu Energy (`ZRMU`)**.

## Ticket Summary

| Field | Detail |
| :--- | :--- |
| **Case ID** | `CASE-03` |
| **Change Request** | [`CHG-2026-0413`](change-request.md) |
| **Related SwitchDesk NZ Ticket** | `SD-1094` (Primary ICP `9990844386Z152A`; tariff mapping & billing batch failure) |
| **Priority / SLA** | P2 High (8-hour resolution SLA — 5 active accounts failing billing; 1 Medically Dependent Consumer in batch) |
| **Related KB** | `KB-105` (Billing Failures), `KB-106` (Retail Tariff Plan Mapping) |
| **Escalation Path** | L1 Service Desk -> L2 Application Support (batch remediation) -> L3 Pricing/Batch Engineering (migration job checkpointing) |

## Impact

- Nightly billing failed for **5 active residential accounts** (`ACC-10031` through `ACC-10035`) with error `ERR_RETIRED_TARIFF: Tariff RES-STD-2025 retired on 2026-02-28`.
- Delayed billing risks bill shock from accumulated multi-period charges, including for one Medically Dependent Consumer (`CUST-1007`, `ACC-10032`).
- Historical closed account `ACC-10036` also carries `RES-STD-2025` for archival reporting and **must not be modified**.

## Root Cause

- Effective `2026-03-01`, Rimu Energy retired `RES-STD-2025` (`TariffStatus = 'RETIRED'`, `ReplacementTariffCode = 'RES-STD-2026'`) and launched `RES-STD-2026`.
- The price-change migration batch timed out mid-run without resuming the final chunk of 5 active accounts, leaving them assigned to `RES-STD-2025`.

## Fix Approach

1. **`01_precheck.sql`**: Inspect `dbo.Tariffs` to confirm `RES-STD-2025` maps to `ACTIVE` replacement `RES-STD-2026`, list all `ACTIVE` accounts failing billing on a `RETIRED` tariff (expect 5), and verify `CLOSED` account `ACC-10036` is excluded.
2. **`02_fix.sql`**: Inside an explicit transaction (`SET XACT_ABORT ON`), verify `RES-STD-2026` is `ACTIVE`, update the exact 5 `ACTIVE` `BILLING_FAILED` accounts from `RES-STD-2025` to `RES-STD-2026`, reset `BillingStatus = 'READY'`, clear `LastBillingError`, enforce `@@ROWCOUNT = 5`, verify zero active accounts remain on any retired tariff, and record the change in `dbo.DataFixAuditLog`.
3. **`03_postcheck.sql`**: Confirm zero `ACTIVE` accounts point to a `RETIRED` tariff, all 5 accounts are `READY` on `RES-STD-2026`, and `CLOSED` account `ACC-10036` remained untouched on `RES-STD-2025`.
4. **`04_rollback.sql`**: Restore the exact 5 accounts back to `RES-STD-2025`, `BillingStatus = 'BILLING_FAILED'`, and their original `LastBillingError` and audit fields with a row-count guard of `5`.
