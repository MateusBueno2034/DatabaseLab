\set ON_ERROR_STOP on
SET TIME ZONE 'UTC';
-- O teste de restauração usa a base demo, pequena o suficiente para agregar todas as linhas.
SELECT format(
    $sql$SELECT %L, count(*), md5(coalesce(string_agg(row_text, E'\n' ORDER BY row_text COLLATE "C"), ''))
         FROM (SELECT row_to_json(r)::text AS row_text FROM %I.%I AS r) AS rows$sql$,
    n.nspname || '.' || c.relname, n.nspname, c.relname
)
FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE n.nspname IN ('shop', 'lab_meta') AND c.relkind IN ('r', 'm')
ORDER BY n.nspname, c.relname
\gexec
