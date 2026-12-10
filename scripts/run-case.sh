#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
EXEC="${SCRIPT_DIR}/sqlcmd-exec.sh"

CASE_DIR_NAME="${1:-}"
if [[ -z "${CASE_DIR_NAME}" ]]; then
  echo "Usage: $0 <case-folder-name>" >&2
  exit 2
fi

CASE_PATH="${REPO_ROOT}/cases/${CASE_DIR_NAME}"
if [[ ! -d "${CASE_PATH}" ]]; then
  echo "ERROR: Case directory not found: ${CASE_PATH}" >&2
  exit 1
fi

echo "================================================================================"
echo "Rimu Energy Data-Fix Runbook: ${CASE_DIR_NAME}"
echo "================================================================================"

echo ""
echo "[1/6] Resetting and seeding synthetic RimuEnergyBilling database..."
"${EXEC}" -d master -f "${REPO_ROOT}/db/00_reset_db.sql" >/dev/null
"${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/db/01_schema.sql" >/dev/null
"${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/db/02_seed_synthetic.sql" >/dev/null
"${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/tests/lib/capture_snapshot.sql"

echo ""
echo "[2/6] Running 01_precheck.sql (read-only)..."
"${EXEC}" -d RimuEnergyBilling -f "${CASE_PATH}/01_precheck.sql"

echo ""
echo "[3/6] Running 02_fix.sql (transactional fix with row-count guard)..."
"${EXEC}" -d RimuEnergyBilling -f "${CASE_PATH}/02_fix.sql"

echo ""
echo "[4/6] Running 03_postcheck.sql (read-only verification)..."
"${EXEC}" -d RimuEnergyBilling -f "${CASE_PATH}/03_postcheck.sql"

echo ""
echo "[5/6] Running 04_rollback.sql (transactional backout)..."
"${EXEC}" -d RimuEnergyBilling -f "${CASE_PATH}/04_rollback.sql"

echo ""
echo "[6/6] Verifying all 9 business tables match pre-fix snapshot..."
"${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/tests/lib/assert_snapshot_restored.sql"

echo ""
echo "DONE: ${CASE_DIR_NAME} completed end-to-end (precheck -> fix -> postcheck -> rollback -> snapshot verified)."
