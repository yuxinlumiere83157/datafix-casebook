# DataFix Casebook — Safe Production SQL Server Data Fixes

[![CI](https://github.com/yuxinlumiere83157/datafix-casebook/actions/workflows/ci.yml/badge.svg)](https://github.com/yuxinlumiere83157/datafix-casebook/actions/workflows/ci.yml)
![SQL Server](https://img.shields.io/badge/SQL%20Server-2022-CC2927)
![Dataset](https://img.shields.io/badge/data-100%25%20synthetic-1d4ed8)
![License](https://img.shields.io/badge/license-MIT-slate)

> Four reproducible SQL Server data-fix cases for a fictional NZ electricity retailer, each with precheck, transactional fix, postcheck, rollback and a change request.

![Case 04 End-to-End Terminal Demo](docs/assets/demo.gif)

---

## The Problem

In L2/L3 application support, some production incidents cannot be resolved through the application UI — a failed nightly batch, a reloaded metering file, or a customer payment typo leaves billing or ICP data in an inconsistent state with an active **SLA** clock ticking. Running ad-hoc `UPDATE` or `DELETE` statements directly against production risks silent data corruption, partial commits, or touching healthy accounts.

This casebook demonstrates a repeatable, change-controlled workflow for **Rimu Energy (`ZRMU`, fictional NZ electricity retailer — companion to [SwitchDesk NZ](https://github.com/yuxinlumiere83157/switchdesk-nz))**:

1. Diagnose and prove blast radius with a read-only **precheck** tied to the incident **ticket** and **KB**.
2. Execute the remediation inside an explicit SQL Server transaction (`SET XACT_ABORT ON`) protected by strict `@@ROWCOUNT` and domain-invariant guards that automatically roll back on any mismatch.
3. Prove resolution with a read-only **postcheck** and record the event in `dbo.DataFixAuditLog`.
4. Maintain a tested **rollback** script and peer-reviewed **change request** before touching production, followed by **escalation** to L3 engineering for permanent root-cause fixes.

> **Synthetic data notice:** All customers, accounts, ICPs (`999...Z*`), participant codes (`ZRMU`, `ZTR*`, `ZDN*`, `ZMP*`), meter reads, invoices, payments, and change records in this repository are **100% synthetic**.

---

## Cases

| Case | Change ID | Related Ticket | Incident / Support Scenario | Row-Count & Invariant Guards | Runbook & CR |
| :--- | :--- | :---: | :--- | :--- | :--- |
| **Case 01** | `CHG-2026-0411` | `SD-1111` | Customer switched retailer, but closed account's ICP link was never end-dated — two `ACTIVE` links block portal access (`KB-101`, `KB-106`) | `@@ROWCOUNT = 1`; successor link active; 0 duplicate active ICPs remaining | [Runbook](cases/case-01-duplicate-active-icp-link/README.md) · [CR](cases/case-01-duplicate-active-icp-link/change-request.md) |
| **Case 02** | `CHG-2026-0412` | `SD-1059` | EIEP3 meter-read file reload inserted duplicate reads and duplicate draft invoice lines ahead of Direct Debit (`KB-105`) | Invoice must be `DRAFT`; soft-void `2` reads + `2` lines + `1` invoice; header equals active line sum (`$252.00`) | [Runbook](cases/case-02-duplicate-meter-reads-invoice-lines/README.md) · [CR](cases/case-02-duplicate-meter-reads-invoice-lines/change-request.md) |
| **Case 03** | `CHG-2026-0413` | `SD-1094` | Post-price-change batch timeout left 5 active accounts (including an MDC customer) on retired tariff `RES-STD-2025`, failing billing (`KB-105`, `KB-106`) | Replacement tariff `ACTIVE`; `@@ROWCOUNT = 5`; `CLOSED` control account `ACC-10036` untouched | [Runbook](cases/case-03-retired-tariff-code-billing-failure/README.md) · [CR](cases/case-03-retired-tariff-code-billing-failure/change-request.md) |
| **Case 04** | `CHG-2026-0414` | `SD-1103` | Customer transposed account digits in bank reference, misallocating `$285.50` to the wrong account and queueing dunning (`KB-105`) | Atomic `1` payment + `2` account updates; ledger conservation check (`$0.00` net drift) | [Runbook](cases/case-04-misallocated-payment-reference-typo/README.md) · [CR](cases/case-04-misallocated-payment-reference-typo/change-request.md) |

---

## One-Command Local Run

Requires **Docker** (Docker Desktop, OrbStack, or Colima) and **make**. No local `sqlcmd` installation is required — the helper scripts automatically use `/opt/mssql-tools18/bin/sqlcmd` inside the SQL Server 2022 container (or host `sqlcmd` in CI).

```bash
make test      # Start SQL Server 2022 and run the full automated suite across all 4 cases
```

Other useful commands:

```bash
make case-04   # Run Case 04 end-to-end (reset -> precheck -> fix -> postcheck -> rollback -> snapshot check)
make case-01   # Run Case 01 end-to-end (also available: case-02, case-03)
make reset     # Reset and re-seed RimuEnergyBilling with synthetic data
make down      # Stop and remove the local SQL Server container and volume
```

### What `make test` Verifies Per Case

For each of the 4 cases, [`scripts/run-tests.sh`](scripts/run-tests.sh) runs a clean-room cycle against SQL Server 2022:

1. Reset `RimuEnergyBilling`, recreate all 10 tables ([`db/01_schema.sql`](db/01_schema.sql)), seed synthetic data ([`db/02_seed_synthetic.sql`](db/02_seed_synthetic.sql)), and snapshot all 9 business tables into `snapshot.*`.
2. Execute `01_precheck.sql`, `02_fix.sql`, `03_postcheck.sql`, and case-specific SQL assertions (`tests/assert_case_0*.sql`).
3. **Negative row-count guard test:** re-execute `02_fix.sql` against the already-fixed database and assert that it throws, rolls back, and leaves the post-fix state untouched.
4. Execute `04_rollback.sql`, assert all 9 business tables match `snapshot.*` row-for-row via bidirectional `EXCEPT` ([`tests/lib/assert_snapshot_restored.sql`](tests/lib/assert_snapshot_restored.sql)), and confirm `dbo.DataFixAuditLog` recorded both `APPLIED` and `ROLLED_BACK`.

GitHub Actions ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)) runs this same suite against a `mcr.microsoft.com/mssql/server:2022-latest` service container on every push and pull request.

---

## What Each File Does

Every folder under `cases/` follows the same predictable L2/L3 runbook layout:

| File | Role in Incident & Change Workflow |
| :--- | :--- |
| `README.md` | Ticket summary, customer impact, SLA priority, root cause, fix approach, KB links, and L3 escalation path |
| `01_precheck.sql` | Read-only diagnostic query proving the defect, blast radius, and exact target IDs before execution |
| `02_fix.sql` | Transactional remediation (`SET XACT_ABORT ON`) with preconditions, strict `@@ROWCOUNT` guards, domain invariants, automatic `ROLLBACK` on mismatch, and audit logging |
| `03_postcheck.sql` | Read-only verification attached to the ticket as closure evidence |
| `04_rollback.sql` | Tested transactional backout script restoring every mutated column to exact pre-change values |
| `change-request.md` | Peer-reviewed change record covering risk, blast radius, test evidence, implementation steps, backout plan, and approvals ([template](docs/change-request-template.md)) |

---

## Schema Scope

[`db/01_schema.sql`](db/01_schema.sql) models a minimal NZ electricity retail billing database (`RimuEnergyBilling`) with 9 business tables (`Customers`, `Tariffs`, `Accounts`, `Icps`, `AccountIcpLinks`, `MeterReads`, `Invoices`, `InvoiceLines`, `Payments`) plus `DataFixAuditLog` to track every approved fix and rollback.

---

*Developed with AI-assisted tooling. All cases, scripts and tests were reviewed and verified by the author.*
