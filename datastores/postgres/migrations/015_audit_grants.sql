-- +goose Up
-- Services writes the cheat level history as raidhub_user and readonly may read the audit schema.
-- The roles exist on production but not in every development database, so each grant is conditional.
-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT USAGE ON SCHEMA "audit" TO raidhub_user;
        GRANT SELECT, INSERT ON "audit"."cheat_level_history" TO raidhub_user;
        GRANT USAGE, SELECT ON SEQUENCE "audit"."cheat_level_history_history_id_seq" TO raidhub_user;
    END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'readonly') THEN
        GRANT USAGE ON SCHEMA "audit" TO readonly;
        GRANT SELECT ON ALL TABLES IN SCHEMA "audit" TO readonly;
    END IF;
END
$$;
-- +goose StatementEnd
