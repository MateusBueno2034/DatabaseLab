\set ON_ERROR_STOP on
\pset pager off
\set pending_query `sed '$s/;$//' /lab/sql/queries/pending_queue.sql`
\set history_query `sed '$s/;$//' /lab/sql/queries/customer_history.sql`

-- Rode em banco dedicado, pois DROP INDEX bloqueia a tabela até o ROLLBACK.
VACUUM (ANALYZE) shop.sales_order;
SELECT version();
SHOW shared_buffers;
SHOW effective_cache_size;
SHOW max_parallel_workers_per_gather;
SELECT count(*) AS orders, count(*) FILTER (WHERE status = 'pending') AS pending
FROM shop.sales_order;

BEGIN;
SET LOCAL max_parallel_workers_per_gather = 0;
SET LOCAL jit = off;
SET LOCAL lock_timeout = '5s';
CREATE TEMP TABLE benchmark_query (name text PRIMARY KEY, sql_body text NOT NULL);
INSERT INTO benchmark_query VALUES ('fila', :'pending_query'), ('histórico', :'history_query');
CREATE TEMP TABLE measurement (scenario text, name text, plan json);

\echo 'Com índices'
EXPLAIN (ANALYZE, BUFFERS)
:pending_query \g
EXPLAIN (ANALYZE, BUFFERS)
:history_query \g

\set scenario 'com índice'
\ir measure.sql

DROP INDEX shop.sales_order_pending_queue, shop.sales_order_customer_history;
\echo 'Sem os dois índices avaliados'
EXPLAIN (ANALYZE, BUFFERS)
:pending_query \g
EXPLAIN (ANALYZE, BUFFERS)
:history_query \g

\set scenario 'sem índice'
\ir measure.sql

SELECT scenario, name AS query, count(*) AS runs,
       round((percentile_cont(0.5) WITHIN GROUP
           (ORDER BY (plan->0->>'Execution Time')::numeric))::numeric, 3) AS median_ms,
       percentile_cont(0.5) WITHIN GROUP
           (ORDER BY (plan->0->'Plan'->>'Shared Hit Blocks')::integer) AS median_hit,
       percentile_cont(0.5) WITHIN GROUP
           (ORDER BY (plan->0->'Plan'->>'Shared Read Blocks')::integer) AS median_read
FROM measurement
GROUP BY scenario, name
ORDER BY name, scenario;
ROLLBACK;
