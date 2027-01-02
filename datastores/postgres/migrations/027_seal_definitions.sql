-- +goose Up
-- Raid and Pantheon seals shown on player profiles (Web-App#783).
-- One row per seal. The first four columns are set here: which Bungie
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

INSERT INTO "definitions"."seal_definition" ("key", "activity_ids", "node_hash", "raid_node_hash")
VALUES
    ('desert-perpetual', '{15,16}', 3954661385, NULL),
    ('salvations-edge', '{14}', 334829503, 2657827258),
    ('crotas-end', '{13}', 238107129, 2782956855),
    ('root-of-nightmares', '{12}', 1976056830, 4114450368),
    ('kings-fall', '{11}', 2613142083, 3596566041),
    ('vow-of-the-disciple', '{10}', 2886738008, 3779087602),
    ('vault-of-glass', '{9}', 3734352323, 132375837),
    ('deep-stone-crypt', '{8}', 2960810718, 1726708384),
    ('garden-of-salvation', '{7}', 1827854727, 615240848),
    ('last-wish', '{4}', 1486062207, 1525933460),
    ('pantheon-monument-of-triumph', '{102}', 548534407, NULL),
    ('pantheon-into-the-light', '{101}', 3492865493, NULL)
ON CONFLICT ("key") DO NOTHING;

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
