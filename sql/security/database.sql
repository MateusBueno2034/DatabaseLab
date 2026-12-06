-- Executado pelo bootstrap também ao restaurar para outro banco.
SELECT current_database() AS lab_database \gset
REVOKE ALL ON DATABASE :"lab_database" FROM PUBLIC;
GRANT CONNECT ON DATABASE :"lab_database" TO lab_admin, lab_operator, lab_analyst, lab_reader;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
