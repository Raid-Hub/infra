-- +goose Up
-- The manifest downloader points every variant of a weapon at one canonical hash. Until it next runs, each weapon
-- is its own canonical.
ALTER TABLE definitions.weapon_definition ADD COLUMN IF NOT EXISTS canonical_hash BIGINT;
UPDATE definitions.weapon_definition SET canonical_hash = hash WHERE canonical_hash IS NULL;
ALTER TABLE definitions.weapon_definition ALTER COLUMN canonical_hash SET NOT NULL;

-- +goose Down
ALTER TABLE definitions.weapon_definition DROP COLUMN canonical_hash;
