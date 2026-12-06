DO $roles$
DECLARE
    profile name;
BEGIN
    FOREACH profile IN ARRAY ARRAY['lab_admin', 'lab_operator', 'lab_analyst', 'lab_reader']
    LOOP
        BEGIN
            EXECUTE format('CREATE ROLE %I NOLOGIN', profile);
        EXCEPTION
            WHEN duplicate_object OR unique_violation THEN
                -- Os perfis são compartilhados pelos bancos do mesmo cluster.
                NULL;
        END;
    END LOOP;
END;
$roles$;
