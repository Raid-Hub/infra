-- +goose Up
-- Raid and Pantheon seals shown on player profiles (Web-App#783).
-- One row per seal. The first four columns are seeded (seeds/seal-definitions.json): which Bungie
-- presentation nodes make up the seal and which RaidHub activities it covers. The manifest-downloader
-- fills the rest from the Bungie manifest, as it does for weapons.
-- Idempotent because CI re-applies migrations after adopting a database that already has the schema.
CREATE TABLE IF NOT EXISTS "definitions"."seal_definition" (
    "key" TEXT NOT NULL PRIMARY KEY,
    "activity_ids" INTEGER[] NOT NULL,
    "node_hash" BIGINT NOT NULL,
    -- The raid's triumph node, for triumphs that are not part of the seal. Bungie has none for some raids.
    "raid_node_hash" BIGINT,
    "record_hash" BIGINT,
    "title" TEXT,
    "icon_path" TEXT,
    "is_legacy" BOOLEAN,
    "triumph_hashes" BIGINT[],
    "other_triumph_hashes" BIGINT[],
    CONSTRAINT "seal_definition_activity_ids_chk" CHECK (cardinality("activity_ids") > 0)
);

-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT SELECT, UPDATE ON "definitions"."seal_definition" TO raidhub_user;
    END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'readonly') THEN
        GRANT SELECT ON "definitions"."seal_definition" TO readonly;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
DROP TABLE IF EXISTS "definitions"."seal_definition";
