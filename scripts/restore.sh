#!/usr/bin/env bash
set -euo pipefail

archive="${1:-}"
target="${2:-}"
if [[ ! "$archive" =~ ^[a-z][a-z0-9_]*[A-Za-z0-9]+\.dump$ ||
      ! "$target" =~ ^[a-z][a-z0-9_]{0,50}$ || ! -f "/backups/$archive" ]]; then
    echo 'Uso: restore.sh <arquivo.dump em backups/> <banco novo>' >&2
    exit 2
fi

export PGUSER="$POSTGRES_USER"
psql -Xq -d postgres -v ON_ERROR_STOP=1 -f /lab/sql/security/roles.sql
createdb --template=template0 "$target"
trap 'dropdb --force --if-exists "$target"' EXIT

pg_restore --exit-on-error --single-transaction -d "$target" "/backups/$archive"
psql -Xq -d "$target" -v ON_ERROR_STOP=1 -f /lab/sql/security/database.sql
psql -X -d "$target" -f /lab/sql/maintenance/verify.sql
trap - EXIT
