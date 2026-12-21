Database schema and server configuration for the production host, run with goose.

Postgres and ClickHouse migrations are plain SQL under `postgres/migrations` and `clickhouse/migrations`, numbered and forward-only. Apply them with the pinned goose release:

    goose -dir datastores/postgres/migrations postgres "$POSTGRES_URL" up
    goose -dir datastores/clickhouse/migrations clickhouse "$CLICKHOUSE_URL" up

Add a schema change as the next numbered file starting with `-- +goose Up`. Statements that contain semicolons inside a body, such as functions, go between `-- +goose StatementBegin` and `-- +goose StatementEnd`. ClickHouse statements must each end with a semicolon.

Postgres `001_baseline.sql` is the production schema as captured on 2026-12-21; the history before it is not replayed. A database that already has that schema (production) is adopted once: run `goose status` to create goose's table, feed `adopt-existing.sql` to the database, then run `goose up`. Check first that the schema really equals the baseline. The ClickHouse files were renumbered when they moved, because goose needs numeric versions (the old `002b_player_population` is now `003`), and `clickhouse/adopt-existing.sql` marks 1 to 7 as applied the same way.

The ClickHouse profile in `clickhouse/users.xml` sets `flatten_nested=0` so `Nested` columns stay `Nested`, as in production. Production also has the extensions pageinspect, pg_stat_statements, pg_trgm and pgmemcache installed, which nothing in the schema uses, so the baseline does not create them.
