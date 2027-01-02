-- +goose Up
-- Raid and Pantheon seals shown on player profiles (Web-App#783).
-- seal_definition says which Bungie presentation nodes make up each seal and which RaidHub activities it
-- covers (rows in seeds/seal-definitions.json). seal_catalog is what Services copies from the Bungie
-- manifest for each of those, one row per language.
-- Idempotent because CI re-applies migrations after adopting a database that already has the schema.
CREATE TABLE IF NOT EXISTS "definitions"."seal_definition" (
    "key" TEXT NOT NULL PRIMARY KEY,
    "activity_ids" INTEGER[] NOT NULL,
    "node_hash" BIGINT NOT NULL,
    -- The raid's triumph node, for triumphs that are not part of the seal. Bungie has none for some raids.
    "raid_node_hash" BIGINT,
    CONSTRAINT "seal_definition_activity_ids_chk" CHECK (cardinality("activity_ids") > 0)
);

CREATE TABLE IF NOT EXISTS "definitions"."seal_catalog" (
    "seal_key" TEXT NOT NULL,
    "language" TEXT NOT NULL,
    "record_hash" BIGINT NOT NULL,
    "title" TEXT NOT NULL,
    "icon_path" TEXT NOT NULL,
    "is_legacy" BOOLEAN NOT NULL,
    "triumphs" JSONB NOT NULL,
    CONSTRAINT "seal_catalog_pkey" PRIMARY KEY ("seal_key", "language"),
    CONSTRAINT "seal_catalog_seal_key_fkey" FOREIGN KEY ("seal_key")
        REFERENCES "definitions"."seal_definition"("key") ON DELETE CASCADE ON UPDATE CASCADE
);

-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT SELECT ON "definitions"."seal_definition" TO raidhub_user;
        GRANT SELECT, INSERT, UPDATE ON "definitions"."seal_catalog" TO raidhub_user;
    END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'readonly') THEN
        GRANT SELECT ON "definitions"."seal_definition" TO readonly;
        GRANT SELECT ON "definitions"."seal_catalog" TO readonly;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
DROP TABLE IF EXISTS "definitions"."seal_catalog";
DROP TABLE IF EXISTS "definitions"."seal_definition";
