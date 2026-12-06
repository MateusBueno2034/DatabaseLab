#!/usr/bin/env bash
set -euo pipefail
umask 077

database="${1:-$POSTGRES_DB}"
[[ "$database" =~ ^[a-z][a-z0-9_]{0,50}$ ]] || { echo 'Nome de banco inválido.' >&2; exit 2; }
staging=$(mktemp -d "/backups/.${database}_XXXXXXXX")
archive="${staging##*/}"
archive="${archive#.}.dump"
trap 'rm -f -- "$staging/$archive"; rmdir -- "$staging"' EXIT
pg_dump -U "$POSTGRES_USER" -d "$database" --format=custom --file="$staging/$archive"
mv -n -- "$staging/$archive" "/backups/$archive"
[[ ! -e "$staging/$archive" ]] || { echo 'Arquivo de backup já existe.' >&2; exit 1; }
basename "$archive"
