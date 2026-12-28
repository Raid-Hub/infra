-- +goose Up
-- The queue of instance changes to copy to ClickHouse serves tables in core and extended and holds no game data, so it gets its own schema.
CREATE SCHEMA IF NOT EXISTS "clickhouse_sync";

-- CI re-applies migrations after adopting a database that already has the schema. There, migration 020 has just made
-- empty copies in core again, and those are dropped.
-- +goose StatementBegin
DO $$
BEGIN
    IF to_regclass('clickhouse_sync.instance_outbox') IS NULL THEN
        ALTER TABLE "core"."instance_outbox" SET SCHEMA "clickhouse_sync";
        ALTER SEQUENCE "core"."instance_replica_version" SET SCHEMA "clickhouse_sync";
    ELSE
        DROP TABLE IF EXISTS "core"."instance_outbox";
        DROP SEQUENCE IF EXISTS "core"."instance_replica_version";
    END IF;

    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT USAGE ON SCHEMA "clickhouse_sync" TO raidhub_user;
    END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'readonly') THEN
        GRANT USAGE ON SCHEMA "clickhouse_sync" TO readonly;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
ALTER TABLE "clickhouse_sync"."instance_outbox" SET SCHEMA "core";
ALTER SEQUENCE "clickhouse_sync"."instance_replica_version" SET SCHEMA "core";
DROP SCHEMA "clickhouse_sync";
