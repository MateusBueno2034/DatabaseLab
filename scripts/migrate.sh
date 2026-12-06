#!/usr/bin/env bash
set -euo pipefail

exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" \
    -d "${1:-$POSTGRES_DB}" -f /lab/sql/migrations/apply.sql
