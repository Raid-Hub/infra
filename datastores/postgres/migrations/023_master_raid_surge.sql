-- +goose Up
-- Master raid surge/modifier set for each Master raid, for each time range where that set held.
-- Surges can change mid-week, so a range is not tied to a reset window (Services#173).
-- One row per (raid, range): activity_id is the RaidHub raid (definitions.activity_definition.id);
-- the collector maps Bungie's milestone activity hash to it through definitions.activity_version.
-- PGCRs do not store these surges, so API lookups match a PGCR's raid and timestamp to the containing range.
-- Idempotent because CI re-applies migrations after adopting a database that already has the schema.
-- Do not backfill rows here.

-- btree_gist lets the exclusion constraint combine activity_id equality with range overlap.
-- It is a trusted extension (PostgreSQL 13+), so a role with CREATE on the database can install it.
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE IF NOT EXISTS "definitions"."master_raid_surge" (
    "activity_id" INTEGER NOT NULL,
    "starts_at" TIMESTAMPTZ NOT NULL,
    "ends_at" TIMESTAMPTZ NOT NULL,
    "modifier_hashes" BIGINT[] NOT NULL,
    "source" TEXT NOT NULL,
    "confidence" TEXT NOT NULL,
    "collected_at" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    "notes" TEXT,
    CONSTRAINT "master_raid_surge_pkey" PRIMARY KEY ("activity_id", "starts_at"),
    CONSTRAINT "master_raid_surge_activity_id_fkey" FOREIGN KEY ("activity_id")
        REFERENCES "definitions"."activity_definition"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "master_raid_surge_window_chk" CHECK ("ends_at" > "starts_at"),
    CONSTRAINT "master_raid_surge_source_chk" CHECK (char_length("source") >= 1),
    CONSTRAINT "master_raid_surge_confidence_chk" CHECK ("confidence" IN ('high', 'medium', 'low')),
    CONSTRAINT "master_raid_surge_hashes_chk" CHECK (array_position("modifier_hashes", NULL) IS NULL),
    -- Ranges for the same raid can never overlap. Ranges are half-open: [starts_at, ends_at).
    -- The GiST index behind this constraint also serves the PGCR lookup
    -- (activity_id = $1 AND tstzrange(starts_at, ends_at, '[)') @> $2).
    CONSTRAINT "master_raid_surge_no_overlap" EXCLUDE USING gist (
        "activity_id" WITH =,
        tstzrange("starts_at", "ends_at", '[)') WITH &&
    )
);

-- Services writes this table as raidhub_user (collector and backfill) and readonly may read it.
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
-- Leaves btree_gist installed; other objects may depend on it.
DROP TABLE IF EXISTS "definitions"."master_raid_surge";
