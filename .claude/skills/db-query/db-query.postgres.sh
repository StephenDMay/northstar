#!/usr/bin/env bash
# Reference script for /db-query on PostgreSQL. /db-query copies it to
# scripts/db-query.sh on first run and adjusts it to the project.
# Runs a single SQL statement against DATABASE_URL via psql.
# Usage: scripts/db-query.sh "<SQL query>"
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"

# Worktrees (e.g. /fleet sessions) may not have the gitignored .env — fall
# back to the main checkout's copy.
if [ ! -f "$ENV_FILE" ]; then
  COMMON_DIR="$(git -C "$SCRIPT_DIR" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
  [ -n "$COMMON_DIR" ] && ENV_FILE="$(dirname "$COMMON_DIR")/.env"
fi

if [ -f "$ENV_FILE" ]; then
  # Line-by-line parse, not `source` — values like DATABASE_URL contain
  # unescaped `&`/`?` that a shell `source` would misinterpret.
  while IFS='=' read -r key value; do
    [ -z "$key" ] && continue
    case "$key" in \#*) continue ;; esac
    if [ -z "${!key:-}" ]; then
      export "$key=$value"
    fi
  done < "$ENV_FILE"
fi

if [ -z "${DATABASE_URL:-}" ]; then
  echo "DATABASE_URL is not set (checked shell env and .env)" >&2
  exit 1
fi

if [ $# -lt 1 ] || [ -z "$1" ]; then
  echo "usage: $0 \"<SQL query>\"" >&2
  exit 1
fi

if ! command -v psql >/dev/null 2>&1; then
  echo "psql not found. Install the PostgreSQL client to use /db-query." >&2
  exit 1
fi

exec psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -c "$1"
