#!/usr/bin/env bash
set -euo pipefail

export PGUSER="$POSTGRES_USER"
source_db="${1:-$POSTGRES_DB}"
target_db="lab_restore_${BASHPID}"
archive=$(bash /lab/scripts/backup.sh "$source_db")
trap 'rm -f -- "/backups/$archive"' EXIT

bash /lab/scripts/restore.sh "$archive" "$target_db"
trap 'dropdb --force --if-exists "$target_db"; rm -f -- "/backups/$archive"' EXIT
before=$(psql -XAtq -d "$source_db" -f /lab/sql/maintenance/fingerprint.sql)
after=$(psql -XAtq -d "$target_db" -f /lab/sql/maintenance/fingerprint.sql)
[[ "$before" == "$after" ]] || { echo 'Divergência entre origem e cópia.' >&2; exit 1; }
echo 'Restauração OK: contagens e hashes das tabelas, agregado mensal e migrations coincidem.'
