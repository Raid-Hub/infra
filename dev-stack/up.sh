#!/usr/bin/env bash
# Start the local RaidHub backing services (Postgres, ClickHouse, RabbitMQ, Prometheus), apply the
# goose migrations, and seed the definitions. Used by API, Services and Discord for local tests.
#
#   RAIDHUB_SERVICES_DIR  path to the Services checkout, used only to run its seed tool
#                         (default: ../../Services next to this repo)
# Requires docker and goose (brew install goose).
set -euo pipefail

INFRA_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SERVICES_DIR="${RAIDHUB_SERVICES_DIR:-$(cd "$INFRA_DIR/../Services" && pwd)}"
COMPOSE=(docker compose -f "$INFRA_DIR/dev-stack/compose.yml")

docker info >/dev/null 2>&1 || { echo "Docker is not running (open -a Docker)"; exit 1; }
command -v goose >/dev/null || { echo "goose is not installed (brew install goose)"; exit 1; }

"${COMPOSE[@]}" up -d postgres clickhouse prometheus
# RabbitMQ is optional: it fails to start when another broker already holds port 5672.
"${COMPOSE[@]}" up -d rabbitmq || echo "rabbitmq not started (port 5672 in use?)"

for _ in $(seq 1 30); do
    "${COMPOSE[@]}" exec -T postgres pg_isready -U dev -d raidhub >/dev/null 2>&1 && break
    sleep 2
done
for _ in $(seq 1 30); do
    curl -fsS "http://localhost:${CLICKHOUSE_HTTP_PORT:-8123}/ping" 2>/dev/null | grep -q Ok && break
    sleep 2
done

PG="postgres://${POSTGRES_USER:-dev}:${POSTGRES_PASSWORD:-password}@localhost:${POSTGRES_PORT:-5432}/${POSTGRES_DB:-raidhub}?sslmode=disable"
CH="clickhouse://default:@localhost:${CLICKHOUSE_PORT:-9000}/default"
goose -dir "$INFRA_DIR/datastores/postgres/migrations" postgres "$PG" up
goose -dir "$INFRA_DIR/datastores/clickhouse/migrations" clickhouse "$CH" up

cd "$SERVICES_DIR"
make env
SEEDS_DIR="$INFRA_DIR/datastores/postgres/seeds" make seed
