-- +goose Up
-- RaidHub Services - PGCR instance ids that are still not found a week after the crawler missed them.
-- process-missed-pgcrs records an id here instead of retrying it, and skips any id already here. Rows are
-- never updated or deleted. Idempotent because CI re-applies migrations after adopting a database that
-- already has the schema.

CREATE TABLE IF NOT EXISTS "core"."missed_pgcr" (
    "instance_id" BIGINT PRIMARY KEY,
    "recorded_at" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    "reason" TEXT NOT NULL
);

-- Services writes this table as raidhub_user and readonly may read it. Schema default privileges
-- already cover tables created by the migrating role; these grants cover databases where they do not.
-- The roles exist on production but not in every development database, so each grant is conditional.
-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT SELECT, INSERT ON "core"."missed_pgcr" TO raidhub_user;
    END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'readonly') THEN
        GRANT SELECT ON "core"."missed_pgcr" TO readonly;
    END IF;
END
$$;
-- +goose StatementEnd
