# Case 02 — Duplicate Meter Reads and Duplicate Invoice Lines After File Reload

> **Synthetic data notice:** All customer names, accounts, ICPs, meter reads, and invoice amounts belong to the fictional NZ electricity retailer **Rimu Energy (`ZRMU`)**.

## Ticket Summary

| Field | Detail |
| :--- | :--- |
| **Case ID** | `CASE-02` |
| **Change Request** | [`CHG-2026-0412`](change-request.md) |
| **Related SwitchDesk NZ Ticket** | `SD-1059` (ICP `9990567221Z1D76`) |
| **Priority / SLA** | P2 High (8-hour resolution SLA — Direct Debit scheduled within 24 hours) |
| **Related KB** | `KB-105` (Billing Anomalies: Duplicate Charges & Overlapping Periods) |
| **Escalation Path** | L1 Service Desk -> L2 Application Support (billing hold & data fix) -> L3 Metering Ingestion Team (loader idempotency fix) |

## Impact

- Small business customer **Kauri Bakery Ltd (`ACC-10021`)** has a `DRAFT` invoice **`INV-2026-0301`** totaling **`$453.60 NZD`** instead of the true **`$252.00 NZD`** (`$201.60` overcharge across two duplicate usage lines).
- Direct Debit release runs within 24 hours; if not remediated while the invoice is still `DRAFT`, the customer will be overcharged and require a manual credit note and bank refund.

## Root Cause

- An operator manually re-processed MEP `ZMP1`'s EIEP3 meter read file as `EIEP3_ZMP1_20260301_01_RELOAD.csv` after an overnight SFTP alert.
- Because the meter-read ingestion pipeline lacked a uniqueness constraint on `(IcpId, ReadDate, RegisterCode, ReadType)` for `ACTIVE` reads, duplicate reads `3003` (`2026-02-15`, `320 kWh`) and `3004` (`2026-02-28`, `310 kWh`) were inserted alongside original reads `3001` and `3002`.
- The billing batch rated every `ACTIVE` read for ICP `9990567221Z1D76`, generating duplicate invoice lines `8004` (`$102.40`) and `8005` (`$99.20`) on `INV-2026-0301`.

## Fix Approach

We follow billing audit best practices: **never hard-delete meter reads or invoice lines**. Instead, void the duplicate rows with an explicit CR reason and recalculate the draft invoice total atomically.

1. **`01_precheck.sql`**: Detect duplicate `ACTIVE` meter reads by `(IcpId, ReadDate, RegisterCode)`, list duplicate `ACTIVE` invoice lines on `INV-2026-0301`, and verify the invoice is still in `DRAFT` status.
2. **`02_fix.sql`**: Inside a single explicit transaction (`SET XACT_ABORT ON`):
   - Void the 2 duplicate `MeterReads` (`3003`, `3004`) with `@@ROWCOUNT = 2` guard.
   - Void the 2 duplicate `InvoiceLines` (`8004`, `8005`) linked to those reads with `@@ROWCOUNT = 2` guard.
   - Recalculate `Invoices.TotalAmountNzd` on `INV-2026-0301` from active lines (`$453.60 -> $252.00`) with `@@ROWCOUNT = 1` guard and assert `TotalAmountNzd = 252.00`.
   - Record the change in `dbo.DataFixAuditLog`.
3. **`03_postcheck.sql`**: Verify zero duplicate `ACTIVE` meter reads, zero `ACTIVE` invoice lines pointing to `VOIDED` reads, and exact reconciliation between `Invoices.TotalAmountNzd` and `SUM(InvoiceLines.LineAmountNzd)` across all invoices.
4. **`04_rollback.sql`**: Restore `MeterReads`, `InvoiceLines`, and `Invoices.TotalAmountNzd` to their exact pre-fix values with row-count guards on every statement.
