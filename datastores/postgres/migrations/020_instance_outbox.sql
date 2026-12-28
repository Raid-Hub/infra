-- +goose Up
-- Instances whose rows changed and still have to be copied to ClickHouse. The copy worker deletes a row once it is copied.
-- Idempotent because CI re-applies migrations after adopting a database that already has the schema.
CREATE TABLE IF NOT EXISTS "core"."instance_outbox" (
    "seq" BIGSERIAL PRIMARY KEY,
    "instance_id" BIGINT NOT NULL,
    "old_date_completed" TIMESTAMPTZ(0),
    "queued_at" TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON COLUMN "core"."instance_outbox"."old_date_completed" IS
    'date_completed before the update or delete. ClickHouse identifies a run by date_completed and instance_id, so without the old date a moved run would be counted twice and a deleted run would stay.';

-- Orders copies of the same instance in ClickHouse: the highest version wins.
CREATE SEQUENCE IF NOT EXISTS "core"."instance_replica_version";

-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT SELECT, INSERT, DELETE ON "core"."instance_outbox" TO raidhub_user;
        GRANT USAGE, SELECT ON SEQUENCE "core"."instance_outbox_seq_seq" TO raidhub_user;
        GRANT USAGE, SELECT ON SEQUENCE "core"."instance_replica_version" TO raidhub_user;
    END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'readonly') THEN
        GRANT SELECT ON "core"."instance_outbox" TO readonly;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
DROP TABLE IF EXISTS "core"."instance_outbox";
DROP SEQUENCE IF EXISTS "core"."instance_replica_version";
