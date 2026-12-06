\set ON_ERROR_STOP on
BEGIN;
SELECT pg_advisory_xact_lock(60112026);

CREATE SCHEMA IF NOT EXISTS lab_meta;
CREATE TABLE IF NOT EXISTS lab_meta.migration (
    version integer PRIMARY KEY,
    applied_at timestamptz NOT NULL DEFAULT now()
);

SELECT NOT EXISTS (SELECT FROM lab_meta.migration WHERE version = 1) AS pending \gset
\if :pending
    \ir 001_schema.sql
    INSERT INTO lab_meta.migration (version) VALUES (1);
\endif
SELECT NOT EXISTS (SELECT FROM lab_meta.migration WHERE version = 2) AS pending \gset
\if :pending
    \ir 002_operations.sql
    INSERT INTO lab_meta.migration (version) VALUES (2);
\endif
SELECT NOT EXISTS (SELECT FROM lab_meta.migration WHERE version = 3) AS pending \gset
\if :pending
    \ir 003_analytics.sql
    INSERT INTO lab_meta.migration (version) VALUES (3);
\endif
COMMIT;
