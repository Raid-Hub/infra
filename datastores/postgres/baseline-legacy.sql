-- One-time adoption of goose on a database the old runner migrated.
-- Requires goose_db_version to exist (run `goose status` first) and copies every
-- applied version from the legacy _migrations table. Safe to re-run.
INSERT INTO goose_db_version (version_id, is_applied)
SELECT substring(name FROM '^[0-9]+')::bigint, true
FROM _migrations m
WHERE NOT EXISTS (
    SELECT 1 FROM goose_db_version g
    WHERE g.is_applied AND g.version_id = substring(m.name FROM '^[0-9]+')::bigint
)
ORDER BY substring(name FROM '^[0-9]+')::bigint;
