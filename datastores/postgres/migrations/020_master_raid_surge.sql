-- +goose Up
-- Master raid surge/modifier set for each reset window.
-- Game-wide schedule metadata, joined to a PGCR by timestamp like definitions.season.
-- PGCRs do not store these surges, so API lookups join a PGCR timestamp to the containing interval.
-- Idempotent because CI re-applies migrations after adopting a database that already has the schema.
-- Do not backfill rows here.

CREATE TABLE IF NOT EXISTS "definitions"."master_raid_surge" (
    "starts_at" TIMESTAMPTZ NOT NULL,
    "ends_at" TIMESTAMPTZ NOT NULL,
    "modifier_hashes" BIGINT[] NOT NULL,
    "source" TEXT NOT NULL,
    "confidence" TEXT NOT NULL,
    "collected_at" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    "notes" TEXT,
    CONSTRAINT "master_raid_surge_pkey" PRIMARY KEY ("starts_at"),
    CONSTRAINT "master_raid_surge_window_chk" CHECK ("ends_at" > "starts_at"),
    CONSTRAINT "master_raid_surge_source_chk" CHECK (char_length("source") >= 1),
    CONSTRAINT "master_raid_surge_confidence_chk" CHECK ("confidence" IN ('high', 'medium', 'low')),
    CONSTRAINT "master_raid_surge_hashes_chk" CHECK (array_position("modifier_hashes", NULL) IS NULL)
);

-- PGCR lookup is starts_at <= t AND t < ends_at. The primary key covers the opening bound;
-- ends_at is unique so each interval has one close, and that index covers the exclusive end.
CREATE UNIQUE INDEX IF NOT EXISTS "master_raid_surge_ends_at_key" ON "definitions"."master_raid_surge" ("ends_at");

-- Services writes this table as raidhub_user (collector upserts and backfill) and readonly may read it.
-- Schema default privileges already cover tables created by the migrating role; these grants cover
-- databases where they do not. The roles exist on production but not in every development database,
-- so each grant is conditional.
-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT SELECT, INSERT, UPDATE ON "definitions"."master_raid_surge" TO raidhub_user;
    END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'readonly') THEN
        GRANT SELECT ON "definitions"."master_raid_surge" TO readonly;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
DROP TABLE IF EXISTS "definitions"."master_raid_surge";
