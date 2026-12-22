-- One-time adoption of goose on a database whose schema already equals migrations 001 to 012 (production).
-- Requires goose_db_version to exist (run `goose status` first). Safe to re-run.
INSERT INTO goose_db_version (version_id, is_applied)
SELECT v, true
FROM generate_series(1, 12) AS v
WHERE NOT EXISTS (SELECT 1 FROM goose_db_version g WHERE g.version_id = v AND g.is_applied)
ORDER BY v;
