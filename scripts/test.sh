#!/usr/bin/env bash
set -euo pipefail

export PGUSER="$POSTGRES_USER"
export PGDATABASE="lab_test_${BASHPID}"
createdb "$PGDATABASE"
trap 'dropdb --force --if-exists "$PGDATABASE"' EXIT
bash /lab/scripts/migrate.sh "$PGDATABASE" >/dev/null
psql -Xq -v ON_ERROR_STOP=1 -c 'CREATE SCHEMA tap; CREATE EXTENSION pgtap WITH SCHEMA tap;'
prove --exec 'psql -XqAt -v ON_ERROR_STOP=1 -f' /lab/tests/shop.sql

# A fixture de concorrência usa IDs fixos em outro banco vazio.
transaction_db="$PGDATABASE"
PGDATABASE="${transaction_db}_race"
createdb "$PGDATABASE"
trap 'dropdb --force --if-exists "$PGDATABASE"; dropdb --force --if-exists "$transaction_db"' EXIT
bash /lab/scripts/migrate.sh "$PGDATABASE" >/dev/null
bash /lab/tests/concurrency.sh
