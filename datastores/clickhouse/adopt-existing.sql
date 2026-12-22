-- One-time adoption of goose on a ClickHouse database whose tables already equal migrations 001 to 007.
-- Requires goose_db_version to exist (run `goose status` first). Safe to re-run.
INSERT INTO goose_db_version (version_id, is_applied)
SELECT v, 1
FROM (SELECT arrayJoin([1, 2, 3, 4, 5, 6, 7]) AS v)
WHERE v NOT IN (SELECT version_id FROM goose_db_version WHERE is_applied = 1)
ORDER BY v;
