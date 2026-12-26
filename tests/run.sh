#!/usr/bin/env bash
# Runs the tests on a throwaway PostgreSQL, deleted afterwards.
# If PGHOST is already set (as in GitHub Actions), that server is used instead.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -z "${PGHOST:-}" ]; then
  export LC_ALL="${LC_ALL:-en_US.UTF-8}"  # PostgreSQL on a Mac refuses to start without one
  tmp=$(mktemp -d /tmp/n8n-test.XXXXXX)
  trap 'pg_ctl -D "$tmp/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT
  initdb -D "$tmp/data" -U postgres -A trust -E UTF8 --no-sync >/dev/null
  pg_ctl -D "$tmp/data" -w -l "$tmp/log" -o "-c listen_addresses='' -k $tmp" start >/dev/null
  export PGHOST="$tmp" PGUSER=postgres
fi

createdb automation_test
export PGDATABASE=automation_test
for file in database/*.sql; do psql -q -v ON_ERROR_STOP=1 -f "$file"; done
node --test tests/workflows.test.mjs
