SELECT set_config('lab.benchmark_scenario', :'scenario', true);
DO $$
DECLARE
    sample json;
    target record;
BEGIN
    FOR target IN SELECT * FROM benchmark_query ORDER BY name LOOP
        FOR run IN 1..6 LOOP
            EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || target.sql_body INTO sample;
            IF run > 1 THEN
                INSERT INTO measurement VALUES (
                    current_setting('lab.benchmark_scenario'), target.name, sample
                );
            END IF;
        END LOOP;
    END LOOP;
END;
$$;
