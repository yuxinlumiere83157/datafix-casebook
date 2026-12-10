# Case 04 — Payment Allocated to Wrong Account Due to Reference Typo

> **Synthetic data notice:** All customer names, accounts, ICPs, bank remittance strings, and payment amounts belong to the fictional NZ electricity retailer **Rimu Energy (`ZRMU`)**.

## Ticket Summary

| Field | Detail |
| :--- | :--- |
| **Case ID** | `CASE-04` |
| **Change Request** | [`CHG-2026-0414`](change-request.md) |
| **Related SwitchDesk NZ Ticket** | `SD-1103` (ICP `9990915657Z13E1`; remittance reference allocation exception) |
| **Priority / SLA** | P2 High (8-hour resolution SLA — automated dunning reminder queued on paid customer) |
| **Related KB** | `KB-105` (Payment Allocation Exceptions & Dunning Holds) |
| **Escalation Path** | L1 Service Desk (bank receipt verification) -> L2 Application Support (ledger reallocation) -> Finance Reconciliation Team (end-of-day control check) |

## Impact

- Customer **Tama Kauri (`ACC-10042`)** paid his February invoice (`INV-2026-0303`, `$285.50 NZD`) on `2026-03-14`, but his account still shows `$285.50` owing and has entered `DunningStatus = 'REMINDER_QUEUED'`.
- Unrelated customer **Aroha Patel (`ACC-10024`)** received an unexpected `-$285.50` credit balance that does not belong to her.

## Root Cause

- When initiating the NZ bank transfer, Tama Kauri transposed the last two digits of his account number (`10042` -> `10024`), producing remittance text `BILL PAY 10024 - T. KAURI`.
- The automated bank remittance job matched strictly on the numeric token `10024` without cross-checking the payer surname against `dbo.Customers.FullName`, allocating `PAY-2026-90014` (`$285.50`) to `ACC-10024`.

## Fix Approach

1. **`01_precheck.sql`**: Inspect payment `PAY-2026-90014` (`PaymentId = 90014`), confirm the remittance text (`T. KAURI`) matches `ACC-10042` (`Tama Kauri`) rather than `ACC-10024` (`Aroha Patel`), and display current balances and dunning status on both accounts.
2. **`02_fix.sql`**: Inside a single explicit transaction (`SET XACT_ABORT ON`):
   - Capture the combined ledger balance across `ACC-10024` and `ACC-10042` before changes (`$0.00`).
   - Reassign `Payments.AccountId` on `PaymentId = 90014` from `10024` to `10042` and record the CR reference in `Notes` (`@@ROWCOUNT = 1`).
   - Reverse the `-$285.50` credit on `ACC-10024` (`BalanceNzd = BalanceNzd + 285.50 -> $0.00`, `@@ROWCOUNT = 1`).
   - Apply the `$285.50` credit to `ACC-10042` (`BalanceNzd = BalanceNzd - 285.50 -> $0.00`) and clear `DunningStatus = 'NONE'` (`@@ROWCOUNT = 1`).
   - Enforce a **conservation-of-funds invariant**: verify `SUM(BalanceNzd)` across both accounts is identical before and after the transfer; roll back on any variance.
   - Log the reallocation in `dbo.DataFixAuditLog`.
3. **`03_postcheck.sql`**: Confirm `PAY-2026-90014` now points to `ACC-10042`, both accounts have `$0.00` balance, `ACC-10042` has `DunningStatus = 'NONE'`, and total payments across the database are unchanged.
4. **`04_rollback.sql`**: Atomically restore `PAY-2026-90014` to `ACC-10024`, restore both account balances (`-$285.50` and `+$285.50`), and restore `DunningStatus = 'REMINDER_QUEUED'` with row-count guards on every statement.
