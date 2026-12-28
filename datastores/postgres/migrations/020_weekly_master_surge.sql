-- +goose Up
-- Weekly Master raid surge/modifier set for each Tuesday 17:00 UTC reset window.
-- Game-wide weekly schedule metadata, joined to a PGCR by timestamp like definitions.season.
-- PGCRs do not store weekly surges, so API lookups join a PGCR timestamp to the containing week.
-- Idempotent because CI re-applies migrations after adopting a database that already has the schema.
-- Do not backfill rows here.

CREATE TABLE IF NOT EXISTS "definitions"."weekly_master_surge" (
    "week_start" TIMESTAMPTZ NOT NULL,
    "week_end" TIMESTAMPTZ NOT NULL,
    "modifier_hashes" BIGINT[] NOT NULL,
    "source" TEXT NOT NULL,
    "confidence" TEXT NOT NULL,
    "collected_at" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    "notes" TEXT,
    "evidence" JSONB NOT NULL DEFAULT '{}'::jsonb,
    CONSTRAINT "weekly_master_surge_pkey" PRIMARY KEY ("week_start"),
    CONSTRAINT "weekly_master_surge_week_start_chk" CHECK (
        EXTRACT(DOW FROM "week_start" AT TIME ZONE 'UTC') = 2
        AND EXTRACT(HOUR FROM "week_start" AT TIME ZONE 'UTC') = 17
        AND EXTRACT(MINUTE FROM "week_start" AT TIME ZONE 'UTC') = 0
        AND EXTRACT(SECOND FROM "week_start" AT TIME ZONE 'UTC') = 0
    ),
    CONSTRAINT "weekly_master_surge_week_end_chk" CHECK ("week_end" = "week_start" + INTERVAL '7 days'),
    CONSTRAINT "weekly_master_surge_source_chk" CHECK (char_length("source") >= 1),
    CONSTRAINT "weekly_master_surge_confidence_chk" CHECK ("confidence" IN ('high', 'medium', 'low')),
    CONSTRAINT "weekly_master_surge_hashes_chk" CHECK (array_position("modifier_hashes", NULL) IS NULL)
);

-- PGCR lookup is week_start <= t AND t < week_end. The primary key covers the opening bound;
-- week_end is unique because it is always week_start plus seven days, and that index covers the exclusive close.
CREATE UNIQUE INDEX IF NOT EXISTS "weekly_master_surge_week_end_key" ON "definitions"."weekly_master_surge" ("week_end");

-- Services writes this table as raidhub_user (collector upserts and backfill) and readonly may read it.
-- Schema default privileges already cover tables created by the migrating role; these grants cover
-- databases where they do not. The roles exist on production but not in every development database,
-- so each grant is conditional.
-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT SELECT, INSERT, UPDATE ON "definitions"."weekly_master_surge" TO raidhub_user;
    END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'readonly') THEN
        GRANT SELECT ON "definitions"."weekly_master_surge" TO readonly;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
DROP TABLE IF EXISTS "definitions"."weekly_master_surge";
