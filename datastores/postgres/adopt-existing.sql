-- One-time adoption of goose on a database whose schema already equals 001_baseline.
-- Requires goose_db_version to exist (run `goose status` first). Safe to re-run.
INSERT INTO goose_db_version (version_id, is_applied)
SELECT 1, true
WHERE NOT EXISTS (SELECT 1 FROM goose_db_version WHERE version_id = 1 AND is_applied);
