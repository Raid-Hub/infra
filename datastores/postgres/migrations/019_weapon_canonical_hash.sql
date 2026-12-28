-- +goose Up
-- The manifest downloader points every variant of a weapon at one canonical hash, but it only runs on a new Bungie
-- manifest. Until then, weapons that share a name and icon share a canonical hash.
ALTER TABLE definitions.weapon_definition ADD COLUMN IF NOT EXISTS canonical_hash BIGINT;
UPDATE definitions.weapon_definition AS w
SET canonical_hash = g.canonical_hash
FROM (
    SELECT hash, MIN(hash) OVER (PARTITION BY name, slot, icon_path) AS canonical_hash
    FROM definitions.weapon_definition
) AS g
WHERE w.hash = g.hash AND w.canonical_hash IS NULL;
ALTER TABLE definitions.weapon_definition ALTER COLUMN canonical_hash SET NOT NULL;

-- +goose Down
ALTER TABLE definitions.weapon_definition DROP COLUMN canonical_hash;
