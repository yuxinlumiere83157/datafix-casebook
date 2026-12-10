# Change Request: `CHG-2026-0411` — End-Date Stale Active Account-ICP Link

## Metadata

| Field | Value |
| :--- | :--- |
| **Change ID** | `CHG-2026-0411` |
| **Change Type** | Expedited Standard Data Fix |
| **Linked Ticket** | SwitchDesk NZ `SD-1111` (P2 High, 8h SLA) |
| **Related KB** | `KB-101`, `KB-106` |
| **Target Database** | `RimuEnergyBilling` (SQL Server 2022) |
| **Requested By** | L2 Application Support |
| **Peer Reviewer** | L3 Billing Platform DBA |
| **Change Approver** | Retail Operations Lead |
| **Execution Window** | 2026-03-18 10:00–10:30 NZDT (outside nightly billing run) |

## Summary & Business Justification

After a retailer switch on `2026-02-28`, closed account `ACC-10011` retained an `ACTIVE` row (`AccountIcpLinkId = 2001`) on ICP `9990979009Z2925` alongside active occupant `ACC-10012` (`AccountIcpLinkId = 2002`). The duplicate active link causes `AUTH_401_ICP_UNLINKED` in the customer portal and introduces dual-billing risk on the upcoming cycle. No UI endpoint exists to retroactively end-date a closed account's link.

## Risk Assessment

- **Risk Level:** Low
- **Blast Radius:** Exactly 1 row in `dbo.AccountIcpLinks` (`AccountIcpLinkId = 2001`), plus 1 audit row in `dbo.DataFixAuditLog`.
- **Safeguards:**
  - Precondition check confirms successor link `2002` (`ACC-10012`) is `ACTIVE` before updating `2001`.
  - Explicit transaction with `SET XACT_ABORT ON`.
  - Strict `@@ROWCOUNT = 1` guard triggers automatic `ROLLBACK` on mismatch.
  - Post-mutation invariant verifies zero ICPs remain with > 1 `ACTIVE` link.

## Pre-Production Test Evidence

- Verified in local SQL Server 2022 container (`make case-01` and `make test`):
  - `01_precheck.sql` identified 1 duplicate ICP (`9990979009Z2925`) and 1 target row (`AccountIcpLinkId = 2001`).
  - `02_fix.sql` committed cleanly (`1` row updated).
  - `03_postcheck.sql` confirmed `DuplicateActiveIcpCount = 0` and single active link on `ACC-10012`.
  - Re-executing `02_fix.sql` tripped `THROW 50102` and rolled back with zero mutations.
  - `04_rollback.sql` restored all 9 business tables to a zero-diff match against the pre-fix snapshot.

## Implementation Plan

1. Run `01_precheck.sql` and verify `ExpectedRowsToUpdate = 1` for `AccountIcpLinkId = 2001`.
2. Execute `02_fix.sql` and confirm `CASE-01 FIX COMMITTED`.
3. Run `03_postcheck.sql` and attach output to ticket `SD-1111`.
4. Confirm customer portal access for `ACC-10012` and raise a follow-up L3 problem ticket to add a filtered unique index `UX_AccountIcpLinks_ActiveIcp` on `dbo.AccountIcpLinks (IcpId) WHERE LinkStatus = 'ACTIVE'`.

## Backout Plan

1. Execute `04_rollback.sql` to restore `AccountIcpLinkId = 2001` (`EffectiveTo = NULL`, `LinkStatus = 'ACTIVE'`).
2. Re-run `01_precheck.sql` to confirm exact restoration.
3. Escalate to L3 Platform Engineering if the switch sync job re-activates the closed link.

## Approval Sign-Off

| Role | Name | Decision | Date (NZDT) |
| :--- | :--- | :---: | :--- |
| **Peer Reviewer (L3 DBA)** | _S. Patel (Synthetic)_ | Approved | 2026-03-18 |
| **Change Approver (Ops Lead)** | _M. Tui (Synthetic)_ | Approved | 2026-03-18 |
| **Implementer (L2 Support)** | _R. Huang_ | Executed | 2026-03-18 |
