#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
EXEC="${SCRIPT_DIR}/sqlcmd-exec.sh"

CASES=(
  "CASE-01|case-01-duplicate-active-icp-link|tests/assert_case_01_postfix.sql"
  "CASE-02|case-02-duplicate-meter-reads-invoice-lines|tests/assert_case_02_postfix.sql"
  "CASE-03|case-03-retired-tariff-code-billing-failure|tests/assert_case_03_postfix.sql"
  "CASE-04|case-04-misallocated-payment-reference-typo|tests/assert_case_04_postfix.sql"
)

PASSED=0
TOTAL=${#CASES[@]}

echo "================================================================================"
echo "Rimu Energy Data-Fix Casebook — Automated SQL Server Verification Suite"
echo "================================================================================"

for entry in "${CASES[@]}"; do
  IFS='|' read -r CASE_ID CASE_DIR ASSERT_FILE <<< "${entry}"
  CASE_PATH="${REPO_ROOT}/cases/${CASE_DIR}"

  echo ""
  echo "--------------------------------------------------------------------------------"
  echo "Testing ${CASE_ID} (${CASE_DIR})"
  echo "--------------------------------------------------------------------------------"

  echo "  1. Reset DB, apply schema, seed synthetic data, capture 9-table snapshot..."
  "${EXEC}" -d master -f "${REPO_ROOT}/db/00_reset_db.sql" >/dev/null
  "${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/db/01_schema.sql" >/dev/null
  "${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/db/02_seed_synthetic.sql" >/dev/null
  "${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/tests/lib/capture_snapshot.sql" >/dev/null

  echo "  2. Run 01_precheck.sql..."
  "${EXEC}" -d RimuEnergyBilling -f "${CASE_PATH}/01_precheck.sql" >/dev/null

  echo "  3. Run 02_fix.sql..."
  "${EXEC}" -d RimuEnergyBilling -f "${CASE_PATH}/02_fix.sql"

  echo "  4. Run 03_postcheck.sql & post-fix assertions..."
  "${EXEC}" -d RimuEnergyBilling -f "${CASE_PATH}/03_postcheck.sql" >/dev/null
  "${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/${ASSERT_FILE}"

  echo "  5. Negative guard test: re-running 02_fix.sql must abort & roll back..."
  if "${EXEC}" -d RimuEnergyBilling -f "${CASE_PATH}/02_fix.sql" >/dev/null 2>&1; then
    echo "  FAIL: Re-running ${CASE_ID}/02_fix.sql succeeded unexpectedly; row-count guard did not trip!" >&2
    exit 1
  fi
  # Confirm database remains in valid post-fix state after guarded rollback
  "${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/${ASSERT_FILE}" >/dev/null
  echo "  PASS: Row-count guard rejected repeat execution and rolled back cleanly."

  echo "  6. Run 04_rollback.sql..."
  "${EXEC}" -d RimuEnergyBilling -f "${CASE_PATH}/04_rollback.sql"

  echo "  7. Assert all 9 business tables match original pre-fix snapshot & audit log..."
  "${EXEC}" -d RimuEnergyBilling -f "${REPO_ROOT}/tests/lib/assert_snapshot_restored.sql"
  "${EXEC}" -d RimuEnergyBilling -q "
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.DataFixAuditLog WHERE CaseId = '${CASE_ID}' AND ActionType = 'ROLLED_BACK')
      THROW 51999, 'ASSERT FAIL: ROLLED_BACK audit log entry missing for ${CASE_ID}.', 1;
    PRINT 'PASS: ${CASE_ID} audit log recorded both APPLIED and ROLLED_BACK.';
  "

  PASSED=$((PASSED + 1))
done

echo ""
echo "================================================================================"
echo "ALL TESTS PASSED: ${PASSED}/${TOTAL} cases verified (precheck, fix, postcheck, guard, rollback, 9-table snapshot)."
echo "================================================================================"
