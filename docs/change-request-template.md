# Change Request Template (`CHG-YYYY-NNNN`)

> Use this template for all L2/L3 production data-fix changes on `RimuEnergyBilling` (Rimu Energy `ZRMU`, synthetic environment).

## Metadata

| Field | Value |
| :--- | :--- |
| **Change ID** | `CHG-YYYY-NNNN` |
| **Change Type** | Normal / Expedited Data Fix |
| **Linked Ticket / Incident** | `INC-...` / SwitchDesk NZ `SD-...` |
| **Related KB** | `KB-...` |
| **Target Database** | `RimuEnergyBilling` (SQL Server 2022) |
| **Requested By (L2)** | Application Support Analyst |
| **Peer Reviewer (L2/L3)** | Senior Support Engineer / DBA |
| **Change Approver** | Billing Operations Lead / CAB |
| **Maintenance Window** | Off-peak / outside nightly billing batch |

## Summary & Business Justification

Brief statement of the customer-visible symptom, SLA exposure, and why an application UI action cannot resolve the state.

## Risk Assessment

- **Risk Level:** Low / Medium / High
- **Blast Radius:** Exact table(s) and row count(s) affected.
- **Safeguards:** Explicit transaction, `SET XACT_ABORT ON`, strict `@@ROWCOUNT` guard that aborts and rolls back on any unexpected count, read-only precheck and postcheck scripts, and `dbo.DataFixAuditLog` entry.

## Pre-Production Test Evidence

- Executed against disposable SQL Server 2022 container seeded from `db/02_seed_synthetic.sql`.
- Verified `01_precheck.sql` -> `02_fix.sql` -> `03_postcheck.sql` -> row-count guard rejection on repeat run -> `04_rollback.sql` -> zero diff against pre-fix snapshot.

## Implementation Plan

1. Run `01_precheck.sql` and confirm exact target IDs and expected row count.
2. Execute `02_fix.sql` inside an explicit transaction.
3. Run `03_postcheck.sql` and attach output to the ticket.
4. Notify L1/Billing Ops and update ticket within SLA.

## Backout Plan

1. If postcheck fails or downstream reconciliation flags an anomaly, execute `04_rollback.sql`.
2. Re-run `01_precheck.sql` to confirm exact restoration to pre-change state.
3. Escalate to L3 Engineering if an upstream batch job re-triggers the defect.

## Approval Sign-Off

| Role | Name | Decision | Date (NZDT) |
| :--- | :--- | :---: | :--- |
| **Peer Reviewer (SQL / L3)** | _TBD_ | Pending | _YYYY-MM-DD_ |
| **Service Owner / CAB** | _TBD_ | Pending | _YYYY-MM-DD_ |
| **Implementer (L2)** | _TBD_ | Pending | _YYYY-MM-DD_ |
