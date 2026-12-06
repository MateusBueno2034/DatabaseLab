#!/usr/bin/env bash
set -euo pipefail
umask 077

database="${1:-$POSTGRES_DB}"
[[ "$database" =~ ^[a-z][a-z0-9_]{0,50}$ ]] || { echo 'Nome de banco inválido.' >&2; exit 2; }
archive=$(mktemp --suffix=.dump "/backups/${database}_XXXXXXXX")
trap 'rm -f -- "$archive"' EXIT
pg_dump -U "$POSTGRES_USER" -d "$database" --format=custom --file="$archive"
trap - EXIT
basename "$archive"
