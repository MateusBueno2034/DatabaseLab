#!/usr/bin/env bash
set -euo pipefail

case "${1:-demo}" in
    demo) customers=24; products=36; orders=120 ;;
    bench) customers=12000; products=2400; orders=150000 ;;
    *) echo 'Uso: seed.sh [demo|bench] [banco]' >&2; exit 2 ;;
esac

exec psql -X -U "$POSTGRES_USER" -d "${2:-$POSTGRES_DB}" \
    -v customers="$customers" -v next_customer="$((customers + 1))" \
    -v products="$products" -v next_product="$((products + 1))" \
    -v orders="$orders" -v next_order="$((orders + 1))" \
    -f /lab/sql/seeds/generate.sql
