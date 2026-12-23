#!/usr/bin/env bash
# Starts throwaway Postgres and ClickHouse containers and applies the migrations to them, so
# schema_compare.py has what the migrations produce to compare against. Nothing is mounted
# writable and the containers remove themselves on stop.
#
#   fresh-databases.sh start   builds both from the migrations (POSTGRES_UP_TO=N stops Postgres at version N,
#                              SCHEMA_ENGINES="postgres" starts only that one)
#   fresh-databases.sh stop
#
# GOOSE, SCHEMA_PG_PORT, SCHEMA_CH_PORT, SCHEMA_PG_NAME and SCHEMA_CH_NAME override the defaults.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
goose="${GOOSE:-goose}"
pg_name="${SCHEMA_PG_NAME:-rh-schema-pg}"
ch_name="${SCHEMA_CH_NAME:-rh-schema-ch}"
pg_port="${SCHEMA_PG_PORT:-55461}"
ch_port="${SCHEMA_CH_PORT:-19061}"
pg_image="${SCHEMA_PG_IMAGE:-postgres:13}"
ch_image="${SCHEMA_CH_IMAGE:-clickhouse/clickhouse-server:24.7.4}"

engines="${SCHEMA_ENGINES:-postgres clickhouse}"

wants() {
  [[ " $engines " == *" $1 "* ]]
}

# The postgres image runs its init scripts on a socket-only server and then restarts, so readiness is probed over TCP.
start_postgres() {
  docker run -d --rm --name "$pg_name" -e POSTGRES_USER=dev -e POSTGRES_PASSWORD=password -e POSTGRES_DB=raidhub \
    -p "127.0.0.1:$pg_port:5432" -v "$root/datastores/postgres/init:/docker-entrypoint-initdb.d:ro" "$pg_image" >/dev/null
  until docker exec -e PGPASSWORD=password "$pg_name" psql -h 127.0.0.1 -U dev -d raidhub -Atqc 'select 1' >/dev/null 2>&1; do sleep 2; done
  local pg_dsn="postgres://dev:password@127.0.0.1:$pg_port/raidhub?sslmode=disable"
  if [ -n "${POSTGRES_UP_TO:-}" ]; then
    "$goose" -dir "$root/datastores/postgres/migrations" postgres "$pg_dsn" up-to "$POSTGRES_UP_TO"
  else
    "$goose" -dir "$root/datastores/postgres/migrations" postgres "$pg_dsn" up
  fi
}

start_clickhouse() {
  docker run -d --rm --name "$ch_name" -p "127.0.0.1:$ch_port:9000" \
    -v "$root/datastores/clickhouse/named_collections.xml:/etc/clickhouse-server/config.d/named_collections.xml:ro" \
    -v "$root/datastores/clickhouse/users.xml:/etc/clickhouse-server/users.d/users.xml:ro" "$ch_image" >/dev/null
  until docker exec "$ch_name" clickhouse-client -q 'select 1' >/dev/null 2>&1; do sleep 2; done
  "$goose" -dir "$root/datastores/clickhouse/migrations" clickhouse "clickhouse://default:@127.0.0.1:$ch_port/default" up
}

start() {
  ! wants postgres || start_postgres
  ! wants clickhouse || start_clickhouse
}

stop() {
  docker rm -f "$pg_name" "$ch_name" >/dev/null 2>&1 || true
}

case "${1:-}" in
  start) start ;;
  stop) stop ;;
  *) echo "usage: $0 start|stop" >&2; exit 64 ;;
esac
