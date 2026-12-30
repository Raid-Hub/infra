Database schema and server configuration for the production host, run with goose.

Postgres and ClickHouse migrations are plain SQL under `postgres/migrations` and `clickhouse/migrations`, numbered and forward-only. Apply them with the pinned goose release:

    goose -dir datastores/postgres/migrations postgres "$POSTGRES_URL" up
    goose -dir datastores/clickhouse/migrations clickhouse "$CLICKHOUSE_URL" up

Add a schema change as the next numbered file starting with `-- +goose Up`. Statements that contain semicolons inside a body, such as functions, go between `-- +goose StatementBegin` and `-- +goose StatementEnd`. ClickHouse statements must each end with a semicolon.

The Postgres migrations produce production's schema. A fresh database built from them has the same schemas, types, tables, columns, constraints, indexes, views, functions and triggers as production, which is checked by comparing catalog definitions rather than dump text. Some names are older than the tables they sit on (for example `raid_definition_pkey` on `activity_version`) because that is what production has. Production also places some tables in tablespaces named `secondary` and `bulk` and has the extensions pageinspect, pg_stat_statements, pg_trgm and pgmemcache installed; the migrations do not recreate either, since they describe the host rather than the schema.

A database that already has the schema (production) is adopted once: run `goose status` to create goose's table, feed `adopt-existing.sql` to the database, then run `goose up`. Check right before adopting that the schema still equals the migrations, because changes can land on production by hand. The ClickHouse files were renumbered when they moved, because goose needs numeric versions (the old `002b_player_population` is now `003`), and `clickhouse/adopt-existing.sql` marks 1 to 7 as applied the same way.

The ClickHouse profile in `clickhouse/users.xml` sets `flatten_nested=0` so `Nested` columns stay `Nested`, as in production.

Migration 008 creates a refreshable materialized view, which ClickHouse 24.7 treats as experimental. The profile in `clickhouse/users.xml` enables it for development and CI. Production does not enable it in its profile, so the `migrations` Ansible role passes it in the connection string. The view keeps refreshing without the setting once it exists.

On production, ClickHouse migrations are applied by the `host` workflow: a merge to main that touches `datastores/clickhouse/migrations` runs the `migrations` role, which installs the pinned goose, copies the migrations to the host and runs `goose up`. The nightly check fails if any ClickHouse migration is pending.

Postgres migrations are applied by the `migrate` job of the same workflow. A merge to main runs the playbook, which copies `postgres/migrations` to the host and installs `/usr/local/bin/raidhub-migrate-postgres`, goose pointed at the local database as the `postgres` user over the socket, so CI holds no database credentials. When `goose status` shows a pending migration, the `migrate` job waits for a required reviewer on the `prod-migrations` GitHub environment and then runs `goose up`. Rejecting the approval fails the run and changes nothing. The nightly check fails while a Postgres migration is pending.

The `schema-check` workflow runs nightly and fails when production's Postgres or ClickHouse catalog differs from what the migrations produce, which includes a merged migration that has not been applied. To run the same comparison by hand, build throwaway databases with `tools/schema/fresh-databases.sh start` and point `tools/schema/schema_compare.py check postgres` at them and at the database to check:

    tools/schema/schema_compare.py check postgres \
      --expected-cmd "docker exec -i rh-schema-pg psql -U dev -d raidhub -X -Atq -v ON_ERROR_STOP=1" \
      --live-cmd "psql -X -Atq -v ON_ERROR_STOP=1 \"$POSTGRES_URL\""

`tools/schema/fresh-databases.sh stop` removes the containers. The ClickHouse comparison covers table names, engines and column types, not table definitions.

## Adding a season

`core.instance.season_id` is a stored generated column computed from `definitions.get_season(date_started)`. Add each new season row (migration plus `seeds/default.json`) before or at its start time. If a row is added late or its start date changes, runs already stored keep the old season until they are rewritten. Re-save the affected ID range in throttled batches with `UPDATE core.instance SET date_started = date_started WHERE ...` so the ClickHouse outbox triggers re-copy them. See Web-App#765, where Heresy (season 26) was missing.
