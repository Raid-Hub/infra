-- +goose Up
-- Episode: Heresy (season 26) started 2025-02-04 17:00 UTC (Bungie manifest). Production never had this row,
-- so core.instance.season_id, which is generated from definitions.get_season(date_started), stored every
-- Heresy run as season 25 (Web-App#765). The seed also had the wrong start date (2025-02-10).
-- Insert the row, or correct its start date where an older seed already added it.
-- Existing instances keep their stored season until they are rewritten: a generated column only recomputes
-- when its row is updated. Re-save affected runs in batches (UPDATE ... SET date_started = date_started),
-- throttled so the ClickHouse outbox keeps up. Production was re-tagged this way on 2026-12-29.
INSERT INTO "definitions"."season" ("id", "short_name", "long_name", "dlc", "start_date")
VALUES (26, 'Heresy', 'Episode: Heresy', 'The Final Shape', '2025-02-04 17:00:00+00')
ON CONFLICT ("id") DO UPDATE SET "start_date" = EXCLUDED."start_date"
WHERE "definitions"."season"."start_date" IS DISTINCT FROM EXCLUDED."start_date";

-- +goose Down
-- Keep the row: removing it would put Heresy runs back into season 25 on their next write.
SELECT 1;
