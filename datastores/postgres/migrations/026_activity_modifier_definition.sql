-- +goose Up
-- Names for the modifier hashes in definitions.activity_modifier. Bungie removes retired modifiers from the
-- manifest, so they are kept here (rows in seeds/activity-modifier-definitions.json). There is deliberately no foreign key from activity_modifier: a modifier
-- nobody has described yet must not stop a range from being recorded.
CREATE TABLE IF NOT EXISTS "definitions"."activity_modifier_definition" (
    "hash" BIGINT NOT NULL PRIMARY KEY,
    "name" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "icon_path" TEXT
);

-- +goose Down
DROP TABLE IF EXISTS "definitions"."activity_modifier_definition";
