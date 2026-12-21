-- One-time adoption of goose on a ClickHouse database the old runner migrated.
-- The old names map to the renumbered files (002b became 003 and later files shifted).
-- Requires goose_db_version to exist (run `goose status` first). Safe to re-run.
INSERT INTO goose_db_version (version_id, is_applied)
SELECT v, 1
FROM (
    SELECT multiIf(
        name = '001_instance_table.sql', 1,
        name = '002_postgres_tables.sql', 2,
        name = '002b_player_population.sql', 3,
        name = '003_postgres_tables.sql', 4,
        name = '004_player_population.sql', 5,
        name = '005_clear_time.sql', 6,
        name = '006_weapon_meta.sql', 7,
        0) AS v
    FROM _migrations
)
WHERE v > 0 AND v NOT IN (SELECT version_id FROM goose_db_version WHERE is_applied = 1)
ORDER BY v;
