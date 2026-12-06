#!/usr/bin/env bash
set -euo pipefail

psql_cmd=(psql -XqAt -v ON_ERROR_STOP=1)
"${psql_cmd[@]}" -f /lab/tests/fixture.sql
logs=$(mktemp -d)
first_pid=
trap 'if [[ -n "$first_pid" ]]; then wait "$first_pid" || true; fi; rm -f "$logs/first" "$logs/second"; rmdir "$logs"' EXIT

PGAPPNAME=lab-buyer-a "${psql_cmd[@]}" >"$logs/first" 2>&1 <<'SQL' &
BEGIN;
SELECT shop.place_order(1, 1, '[{"product_id":1,"quantity":5}]');
DO $wait$
DECLARE
    deadline timestamptz := clock_timestamp() + interval '15 seconds';
BEGIN
    LOOP
        PERFORM pg_stat_clear_snapshot();
        EXIT WHEN EXISTS (
            SELECT FROM pg_stat_activity
            WHERE application_name = 'lab-buyer-b'
              AND pg_backend_pid() = ANY (pg_blocking_pids(pid))
        );
        IF clock_timestamp() >= deadline THEN
            RAISE EXCEPTION 'Sessão B não aguardou o bloqueio de A';
        END IF;
        PERFORM pg_sleep(0.05);
    END LOOP;
END;
$wait$;
COMMIT;
SQL
first_pid=$!

ready=
for attempt in {1..100}; do
    ready=$("${psql_cmd[@]}" -c "SELECT EXISTS (
        SELECT FROM pg_locks l JOIN pg_stat_activity a USING (pid)
        WHERE a.application_name = 'lab-buyer-a'
          AND l.relation = 'shop.product'::regclass
          AND l.mode = 'RowExclusiveLock' AND l.granted)")
    [[ "$ready" == t ]] && break
    sleep 0.05
done
[[ "$ready" == t ]] || { cat "$logs/first"; exit 1; }

if PGAPPNAME=lab-buyer-b "${psql_cmd[@]}" -v VERBOSITY=verbose \
    -c "SELECT shop.place_order(1, 1, '[{\"product_id\":1,\"quantity\":1}]')" >"$logs/second" 2>&1; then
    echo "A segunda compra deveria falhar." >&2
    exit 1
fi
wait "$first_pid" || { cat "$logs/first"; exit 1; }
first_pid=
grep -q '23514: Estoque insuficiente' "$logs/second" || { cat "$logs/second"; exit 1; }

[[ $("${psql_cmd[@]}" -c "SELECT stock_on_hand FROM shop.product WHERE product_id = 1") == 0 ]]
[[ $("${psql_cmd[@]}" -c "SELECT count(*) FROM shop.sales_order") == 1 ]]
[[ $("${psql_cmd[@]}" -c "SELECT sum(delta) FROM shop.stock_movement WHERE product_id = 1") == 0 ]]
echo "Concorrência OK: sessão B bloqueada, uma compra confirmada, saldo final zero."
