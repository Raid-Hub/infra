Database schema and server configuration for the production host, run with goose.

Postgres and ClickHouse migrations are plain SQL under `postgres/migrations` and `clickhouse/migrations`, numbered and forward-only. Apply them with the pinned goose release:

    goose -dir datastores/postgres/migrations postgres "$POSTGRES_URL" up
    goose -dir datastores/clickhouse/migrations clickhouse "$CLICKHOUSE_URL" up

Add a schema change as the next numbered file starting with `-- +goose Up`. Statements that contain semicolons inside a body, such as functions, go between `-- +goose StatementBegin` and `-- +goose StatementEnd`. ClickHouse statements must each end with a semicolon. The ClickHouse profile in `clickhouse/users.xml` sets `flatten_nested=0` so `Nested` columns stay `Nested`, as in production.

Databases that the old Services runner migrated are adopted once: run `goose status` to create goose's table, then feed `baseline-legacy.sql` to the database. For ClickHouse the connection's database must be the one that holds the legacy `_migrations` table. Both scripts are safe to re-run and can be deleted once production has been adopted. Production was not migrated by the old runner (it has no legacy `_migrations` table) and its Postgres schema differs from these files, so do not baseline it until #31 is resolved.

The ClickHouse files were renumbered when they moved, because goose needs numeric versions: the old `002b_player_population` is now `003`, and the files after it moved up by one. `baseline-legacy.sql` carries that mapping.
