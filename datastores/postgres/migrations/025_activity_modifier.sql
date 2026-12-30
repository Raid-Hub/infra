-- +goose Up
-- Rotating modifiers (surges included) for each activity version, for each time range where that set held.
-- Modifiers can change mid-week, so a range is not tied to a reset window (Services#173).
-- One row per (activity, version, range). activity_id is the RaidHub activity (definitions.activity_definition.id)
-- and version_id its difficulty/version (definitions.version_definition.id), so Master and Normal of the same
-- raid keep separate sets. The collector maps Bungie's milestone activity hash to both through
-- definitions.activity_version.
-- PGCRs do not store these modifiers, so API lookups match a PGCR's activity, version and timestamp to the containing range.
-- Idempotent because CI re-applies migrations after adopting a database that already has the schema.
-- Do not backfill rows here.

-- btree_gist lets the exclusion constraint combine key equality with range overlap.
-- It is a trusted extension (PostgreSQL 13+), so a role with CREATE on the database can install it.
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE IF NOT EXISTS "definitions"."activity_modifier" (
    "activity_id" INTEGER NOT NULL,
    "version_id" INTEGER NOT NULL,
    "starts_at" TIMESTAMPTZ NOT NULL,
    "ends_at" TIMESTAMPTZ NOT NULL,
    "modifier_hashes" BIGINT[] NOT NULL,
    "source" TEXT NOT NULL,
    "confidence" TEXT NOT NULL,
    "collected_at" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    "notes" TEXT,
    CONSTRAINT "activity_modifier_pkey" PRIMARY KEY ("activity_id", "version_id", "starts_at"),
    CONSTRAINT "activity_modifier_activity_id_fkey" FOREIGN KEY ("activity_id")
        REFERENCES "definitions"."activity_definition"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "activity_modifier_version_id_fkey" FOREIGN KEY ("version_id")
        REFERENCES "definitions"."version_definition"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "activity_modifier_window_chk" CHECK ("ends_at" > "starts_at"),
    CONSTRAINT "activity_modifier_source_chk" CHECK (char_length("source") >= 1),
    CONSTRAINT "activity_modifier_confidence_chk" CHECK ("confidence" IN ('high', 'medium', 'low')),
    CONSTRAINT "activity_modifier_hashes_chk" CHECK (array_position("modifier_hashes", NULL) IS NULL),
    -- Ranges for the same activity version can never overlap. Ranges are half-open: [starts_at, ends_at).
    -- The GiST index behind this constraint also serves the PGCR lookup
    -- (activity_id = $1 AND version_id = $2 AND tstzrange(starts_at, ends_at, '[)') @> $3).
    CONSTRAINT "activity_modifier_no_overlap" EXCLUDE USING gist (
        "activity_id" WITH =,
        "version_id" WITH =,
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
        GRANT SELECT, INSERT, UPDATE ON "definitions"."activity_modifier" TO raidhub_user;
    END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'readonly') THEN
        GRANT SELECT ON "definitions"."activity_modifier" TO readonly;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
-- Leaves btree_gist installed; other objects may depend on it.
DROP TABLE IF EXISTS "definitions"."activity_modifier";
