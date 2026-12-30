-- +goose Up
-- RaidHub calls seasons 27 and 28 by their expansions.
UPDATE "definitions"."season" SET "long_name" = "dlc" WHERE "id" IN (27, 28);

-- +goose Down
UPDATE "definitions"."season" SET "long_name" = 'Season: ' || "short_name" WHERE "id" IN (27, 28);
