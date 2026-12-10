#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MAX_ATTEMPTS="${SQL_WAIT_ATTEMPTS:-45}"
SLEEP_SECONDS="${SQL_WAIT_INTERVAL:-2}"

echo "Waiting for SQL Server to accept connections..."
for ((i = 1; i <= MAX_ATTEMPTS; i++)); do
  if "${SCRIPT_DIR}/sqlcmd-exec.sh" -d master -q "SET NOCOUNT ON; SELECT 1;" >/dev/null 2>&1; then
    echo "SQL Server is ready (attempt ${i}/${MAX_ATTEMPTS})."
    exit 0
  fi
  sleep "${SLEEP_SECONDS}"
done

echo "ERROR: SQL Server did not become ready within $((MAX_ATTEMPTS * SLEEP_SECONDS))s." >&2
exit 1
