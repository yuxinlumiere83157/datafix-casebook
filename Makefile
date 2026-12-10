.PHONY: up down reset test case-01 case-02 case-03 case-04 help

SHELL := /usr/bin/env bash

help:
	@echo "Rimu Energy Data-Fix Casebook"
	@echo ""
	@echo "  make up       Start local SQL Server 2022 container and wait until ready"
	@echo "  make test     Start SQL Server (if needed) and run all 4 case test suites"
	@echo "  make reset    Reset and re-seed RimuEnergyBilling with synthetic data"
	@echo "  make case-01  Run Case 01 end-to-end (reset -> precheck -> fix -> postcheck -> rollback)"
	@echo "  make case-02  Run Case 02 end-to-end"
	@echo "  make case-03  Run Case 03 end-to-end"
	@echo "  make case-04  Run Case 04 end-to-end"
	@echo "  make down     Stop and remove local SQL Server container"

up:
	docker compose up -d
	./scripts/wait-for-sqlserver.sh

down:
	docker compose down -v

reset: up
	./scripts/sqlcmd-exec.sh -d master -f db/00_reset_db.sql
	./scripts/sqlcmd-exec.sh -d RimuEnergyBilling -f db/01_schema.sql
	./scripts/sqlcmd-exec.sh -d RimuEnergyBilling -f db/02_seed_synthetic.sql

test: up
	./scripts/run-tests.sh

case-01: up
	./scripts/run-case.sh case-01-duplicate-active-icp-link

case-02: up
	./scripts/run-case.sh case-02-duplicate-meter-reads-invoice-lines

case-03: up
	./scripts/run-case.sh case-03-retired-tariff-code-billing-failure

case-04: up
	./scripts/run-case.sh case-04-misallocated-payment-reference-typo
