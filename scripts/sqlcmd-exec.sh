#!/usr/bin/env bash
set -euo pipefail

# Execute a T-SQL file or inline query via host sqlcmd (CI) or local Docker container.
DB_HOST="${DB_HOST:-127.0.0.1}"
DB_PORT="${DB_PORT:-1433}"
DB_USER="${DB_USER:-sa}"
DB_PASSWORD="${MSSQL_SA_PASSWORD:-RimuDatafix!2026}"
DB_NAME="${DB_NAME:-RimuEnergyBilling}"
DOCKER_CONTAINER="${DOCKER_CONTAINER:-rimu-datafix-sqlserver}"

SQL_FILE=""
SQL_QUERY=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    -f|--file)
      SQL_FILE="$2"
      shift 2
      ;;
    -q|--query)
      SQL_QUERY="$2"
      shift 2
      ;;
    -d|--db)
      DB_NAME="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

find_host_sqlcmd() {
  if [[ -n "${SQLCMD_BIN:-}" && -x "${SQLCMD_BIN}" ]]; then
    echo "${SQLCMD_BIN}"
    return 0
  fi
  if command -v sqlcmd >/dev/null 2>&1; then
    command -v sqlcmd
    return 0
  fi
  if [[ -x "/opt/mssql-tools18/bin/sqlcmd" ]]; then
    echo "/opt/mssql-tools18/bin/sqlcmd"
    return 0
  fi
  if [[ -x "/opt/mssql-tools/bin/sqlcmd" ]]; then
    echo "/opt/mssql-tools/bin/sqlcmd"
    return 0
  fi
  return 1
}

if [[ "${FORCE_DOCKER_SQLCMD:-0}" != "1" ]] && HOST_SQLCMD="$(find_host_sqlcmd)"; then
  COMMON_ARGS=(-S "${DB_HOST},${DB_PORT}" -U "${DB_USER}" -P "${DB_PASSWORD}" -d "${DB_NAME}" -C -b -I)
  if [[ -n "${SQL_FILE}" ]]; then
    "${HOST_SQLCMD}" "${COMMON_ARGS[@]}" -i "${SQL_FILE}"
  else
    "${HOST_SQLCMD}" "${COMMON_ARGS[@]}" -Q "${SQL_QUERY}"
  fi
else
  COMMON_ARGS=(-S "localhost" -U "${DB_USER}" -P "${DB_PASSWORD}" -d "${DB_NAME}" -C -b -I)
  if [[ -n "${SQL_FILE}" ]]; then
    docker exec -i "${DOCKER_CONTAINER}" /opt/mssql-tools18/bin/sqlcmd "${COMMON_ARGS[@]}" < "${SQL_FILE}"
  else
    docker exec -i "${DOCKER_CONTAINER}" /opt/mssql-tools18/bin/sqlcmd "${COMMON_ARGS[@]}" -Q "${SQL_QUERY}"
  fi
fi
