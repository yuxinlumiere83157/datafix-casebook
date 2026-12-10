# Change Request: `CHG-2026-0412` — Void Duplicate Meter Reads & Recalculate Draft Invoice

## Metadata

| Field | Value |
| :--- | :--- |
| **Change ID** | `CHG-2026-0412` |
| **Change Type** | Expedited Standard Data Fix |
| **Linked Ticket** | SwitchDesk NZ `SD-1059` (P2 High, 8h SLA — Direct Debit due < 24h) |
| **Related KB** | `KB-105` |
| **Target Database** | `RimuEnergyBilling` (SQL Server 2022) |
| **Requested By** | L2 Application Support |
| **Peer Reviewer** | L3 Billing Engineering Lead |
| **Change Approver** | Billing Operations Manager |
| **Execution Window** | 2026-03-18 11:00–11:30 NZDT (prior to 16:00 Direct Debit cut-off) |

## Summary & Business Justification

A manual reload of `EIEP3_ZMP1_20260301_01_RELOAD.csv` created duplicate `ACTIVE` meter reads (`3003`, `3004`) for ICP `9990567221Z1D76` (`ACC-10021`), causing draft invoice `INV-2026-0301` to double-bill usage (`$453.60` vs true `$252.00`). Soft-voiding the duplicate reads and invoice lines while `INV-2026-0301` is still in `DRAFT` prevents an erroneous Direct Debit collection.

## Risk Assessment

- **Risk Level:** Medium (touches billing tables across 3 tables: `MeterReads`, `InvoiceLines`, `Invoices`)
- **Blast Radius:** 2 rows in `dbo.MeterReads`, 2 rows in `dbo.InvoiceLines`, 1 row in `dbo.Invoices` (5 rows total), plus 1 audit row. Healthy invoice `INV-2026-0302` is untouched.
- **Safeguards:**
  - Hard precondition aborts immediately if `INV-2026-0301` is no longer `DRAFT`.
  - Soft-voids records (`VOIDED`) with CR attribution rather than hard-deleting financial history.
  - Per-statement `@@ROWCOUNT` guards (`2`, `2`, `1`) plus exact recalculated total check (`$252.00`) inside one atomic transaction.

## Pre-Production Test Evidence

- Verified in SQL Server 2022 container (`make case-02` and `make test`):
  - `01_precheck.sql` flagged 2 duplicate active read groups and `$453.60` draft total.
  - `02_fix.sql` committed cleanly and updated `INV-2026-0301` to `$252.00`.
  - `03_postcheck.sql` confirmed `DuplicateActiveReadGroups = 0`, `OrphanedActiveLines = 0`, and `VarianceNzd = 0.00` across all invoices.
  - Repeat run of `02_fix.sql` tripped `THROW 50202` and rolled back cleanly.
  - `04_rollback.sql` restored all 9 business tables with zero diff against pre-fix snapshot.

## Implementation Plan

1. Place Direct Debit hold on `ACC-10021` until postcheck passes.
2. Run `01_precheck.sql` and confirm `INV-2026-0301` is `DRAFT` with `TotalAmountNzd = 453.60`.
3. Execute `02_fix.sql` and confirm `CASE-02 FIX COMMITTED`.
4. Run `03_postcheck.sql`, release Direct Debit hold, and attach evidence to `SD-1059`.
5. Escalate to L3 Metering Ingestion to enforce a filtered unique index on `dbo.MeterReads (IcpId, ReadDate, RegisterCode, ReadType) WHERE ReadStatus = 'ACTIVE'`.

## Backout Plan

1. Keep Direct Debit hold active on `ACC-10021`.
2. Execute `04_rollback.sql` to restore reads `3003`/`3004`, lines `8004`/`8005`, and invoice total `$453.60`.
3. Re-run `01_precheck.sql` to verify restoration and escalate to L3 Billing Engineering.

## Approval Sign-Off

| Role | Name | Decision | Date (NZDT) |
| :--- | :--- | :---: | :--- |
| **Peer Reviewer (L3 Billing)** | _D. Fraser (Synthetic)_ | Approved | 2026-03-18 |
| **Change Approver (Billing Mgr)** | _K. Ngata (Synthetic)_ | Approved | 2026-03-18 |
| **Implementer (L2 Support)** | _R. Huang_ | Executed | 2026-03-18 |
