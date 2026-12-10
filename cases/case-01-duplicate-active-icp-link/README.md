# Case 01 — Duplicate Active Account-ICP Link After Retailer Switch

> **Synthetic data notice:** All customer names, accounts, ICPs, and ticket IDs belong to the fictional NZ electricity retailer **Rimu Energy (`ZRMU`)**.

## Ticket Summary

| Field | Detail |
| :--- | :--- |
| **Case ID** | `CASE-01` |
| **Change Request** | [`CHG-2026-0411`](change-request.md) |
| **Related SwitchDesk NZ Ticket** | `SD-1111` (ICP `9990979009Z2925`) |
| **Priority / SLA** | P2 High (8-hour resolution SLA — customer portal blocked and dual-billing risk) |
| **Related KB** | `KB-101` (Stuck/Post-Switch ICP Links), `KB-106` (Portal ICP Access) |
| **Escalation Path** | L1 Service Desk -> L2 Application Support (data fix) -> L3 Platform Engineering (schema constraint follow-up) |

## Impact

- New residential customer **Hannah McLeod (`ACC-10012`)** cannot view her property in the self-service portal (`AUTH_401_ICP_UNLINKED`) because the ICP lookup API expects a single active account link per ICP.
- If left unresolved before the next billing cycle, the billing extract could attempt to rate usage for ICP `9990979009Z2925` against both the closed account (`ACC-10011`) and the active account (`ACC-10012`).

## Root Cause

- Previous occupant **Wiremu Tane (`ACC-10011`)** switched out on `2026-02-28`. The switch completion job marked `Accounts.AccountStatus = 'CLOSED'` on `ACC-10011`, but failed to end-date `AccountIcpLinks.AccountIcpLinkId = 2001` (`EffectiveTo` stayed `NULL`, `LinkStatus` stayed `'ACTIVE'`).
- When `ACC-10012` moved in on `2026-03-01`, the switch-in job inserted a second `ACTIVE` link (`AccountIcpLinkId = 2002`). Because `dbo.AccountIcpLinks` lacks a filtered unique index (`WHERE LinkStatus = 'ACTIVE'`), the database permitted both active links to coexist.

## Fix Approach

1. **`01_precheck.sql`**: Identify all ICPs with more than one `ACTIVE` link and confirm `AccountIcpLinkId = 2001` belongs to `CLOSED` account `ACC-10011` while `AccountIcpLinkId = 2002` belongs to `ACTIVE` account `ACC-10012`.
2. **`02_fix.sql`**: Inside an explicit transaction (`SET XACT_ABORT ON`), update `AccountIcpLinkId = 2001` to `EffectiveTo = '2026-02-28'` and `LinkStatus = 'ENDED'`. Enforce `@@ROWCOUNT = 1` and verify zero ICPs remain with duplicate active links before committing; roll back on any mismatch. Log the change in `dbo.DataFixAuditLog`.
3. **`03_postcheck.sql`**: Confirm ICP `9990979009Z2925` now has exactly one `ACTIVE` link (`ACC-10012`), zero ICPs globally have duplicate active links, and the audit row exists.
4. **`04_rollback.sql`**: Reopen `AccountIcpLinkId = 2001` to its exact pre-change values (`EffectiveTo = NULL`, `LinkStatus = 'ACTIVE'`, original timestamp and user) with a row-count guard of `1`.
