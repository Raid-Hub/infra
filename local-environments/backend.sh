#!/usr/bin/env bash
# Starts the real RaidHub API and its local dependencies and mints a local API key.
# Writes <web-app>/.env.local when a Web-App checkout is found.
#
# Needs: Docker running, goose, bun, op (1Password CLI, optional), and sibling checkouts of API and
# Services next to this repo (Services supplies the seed tool). See local-environments/README.md.
#
# The API runs from origin/main in its own worktree (../API-local) so it does not depend on whatever
# branch another session has checked out in ../API.
#
# Bungie features (status banner, Destiny manifest, crawling real players) need a Bungie developer key.
# It is read from 1Password (personal account, vault RaidHub, item "Bungie Local API Key 1", field
# credential) or from $BUNGIE_API_KEY. Without a key the site still loads but shows a status error banner.
set -euo pipefail

INFRA_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOT_DIR="$(cd "$INFRA_DIR/.." && pwd)"
API_REPO="${RAIDHUB_API_REPO:-$ROOT_DIR/API}"
API_DIR="${RAIDHUB_API_DIR:-$ROOT_DIR/API-local}"
SERVICES_DIR="${RAIDHUB_SERVICES_DIR:-$ROOT_DIR/Services}"
WEB_DIR="${RAIDHUB_WEB_DIR:-$ROOT_DIR/Web-App}"
# The local environment gets its own Postgres (own compose project, own port) because the API and
# Services test suites run against the shared one on 5432 and delete rows from it.
LOCAL_PG_PROJECT="raidhub-site"
LOCAL_PG_PORT=5434
S3_CONTAINER="raidhub-local-r2"
S3_PORT=4566
# A dedicated port (not the shared default 8000) so other sessions' `bun dev` or test runs do not
# collide with, or kill, this API.
API_PORT="${RAIDHUB_LOCAL_API_PORT:-8100}"
API_METRICS_PORT="${RAIDHUB_LOCAL_API_METRICS_PORT:-8182}"

docker info >/dev/null 2>&1 || { echo "Docker is not running (open -a Docker)"; exit 1; }
[ -d "$API_REPO/.git" ] || { echo "Missing API checkout at $API_REPO"; exit 1; }

command -v goose >/dev/null || { echo "goose is not installed (brew install goose)"; exit 1; }

# Only the services the API shares with the test stack; its Postgres on 5432 belongs to the test suites.
# --no-recreate keeps containers another checkout created from being restarted under whoever is using them.
STACK=(docker compose -f "$INFRA_DIR/dev-stack/compose.yml")
"${STACK[@]}" up -d --no-recreate clickhouse prometheus
"${STACK[@]}" up -d --no-recreate rabbitmq || echo "rabbitmq not started (port 5672 in use?)"
for _ in $(seq 1 30); do
    curl -fsS "http://localhost:8123/ping" 2>/dev/null | grep -q Ok && break
    sleep 2
done
goose -dir "$INFRA_DIR/datastores/clickhouse/migrations" clickhouse "clickhouse://default:@localhost:9000/default?allow_experimental_refreshable_materialized_view=1" up

LOCAL_PG=(docker compose -f "$INFRA_DIR/dev-stack/compose.yml" -p "$LOCAL_PG_PROJECT")
POSTGRES_PORT="$LOCAL_PG_PORT" "${LOCAL_PG[@]}" up -d --no-recreate postgres
for _ in $(seq 1 30); do
    "${LOCAL_PG[@]}" exec -T postgres pg_isready -U dev -d raidhub >/dev/null 2>&1 && break
    sleep 2
done
goose -dir "$INFRA_DIR/datastores/postgres/migrations" postgres \
    "postgres://dev:password@localhost:$LOCAL_PG_PORT/raidhub?sslmode=disable" up
(
    cd "$SERVICES_DIR"
    make env
    POSTGRES_PORT="$LOCAL_PG_PORT" RAIDHUB_INFRA_DIR="$INFRA_DIR" make seed
)

git -C "$API_REPO" fetch origin main -q
if [ -d "$API_DIR" ]; then
    git -C "$API_DIR" checkout -q --detach origin/main
else
    git -C "$API_REPO" worktree add -q --detach "$API_DIR" origin/main
fi
cd "$API_DIR"
bun install --frozen-lockfile >/dev/null

compose_env() { docker compose -f "$INFRA_DIR/dev-stack/compose.yml" exec -T "$1" printenv "$2"; }

[ -f .env ] || cp example.env .env
[ -z "$(tail -c1 .env)" ] || echo >> .env
set_env() {
    if grep -q "^$1=" .env; then
        perl -pi -e "s|^$1=.*|$1=$2|" .env
    else
        printf '%s=%s\n' "$1" "$2" >> .env
    fi
}
# The API's /status reads queues that current Services no longer declares (Raid-Hub/API#188).
for queue in pgcr_blocked pgcr_blocked_retry; do
    curl -s -u "$(compose_env rabbitmq RABBITMQ_DEFAULT_USER):$(compose_env rabbitmq RABBITMQ_DEFAULT_PASS)" -X PUT -H 'content-type: application/json' \
        -d '{"durable":true}' -o /dev/null "http://localhost:15672/api/queues/%2F/$queue" || true
done
PG_PASSWORD="$("${LOCAL_PG[@]}" exec -T postgres printenv POSTGRES_PASSWORD)"
RABBIT_USER="$(compose_env rabbitmq RABBITMQ_DEFAULT_USER)"
RABBIT_PASSWORD="$(compose_env rabbitmq RABBITMQ_DEFAULT_PASS)"
set_env PORT "$API_PORT"
set_env METRICS_PORT "$API_METRICS_PORT"
set_env POSTGRES_HOST localhost
set_env POSTGRES_PORT "$LOCAL_PG_PORT"
set_env POSTGRES_USER dev
set_env POSTGRES_WRITABLE_USER dev
set_env POSTGRES_PASSWORD "$PG_PASSWORD"
set_env POSTGRES_WRITABLE_PASSWORD "$PG_PASSWORD"
set_env RABBITMQ_USER "$RABBIT_USER"
set_env RABBITMQ_PASSWORD "$RABBIT_PASSWORD"
set_env RABBITMQ_PORT 5672
set_env RABBIT_API_USER "$RABBIT_USER"
set_env RABBIT_API_PASSWORD "$RABBIT_PASSWORD"
perl -pi -e 's|^R2_ACCESS_KEY=.*|R2_ACCESS_KEY_ID=localdev|; s|^R2_SECRET=.*|R2_SECRET_ACCESS_KEY=localdev-secret|' .env

BUNGIE_KEY="${BUNGIE_API_KEY:-$(op read "op://RaidHub/Bungie Local API Key 1/credential" --account my.1password.com 2>/dev/null || true)}"
if [ -n "$BUNGIE_KEY" ]; then
    set_env BUNGIE_API_KEY "\"$BUNGIE_KEY\""
else
    echo "warning: no Bungie API key found; Bungie-backed features will show errors"
fi
set_env R2_ENDPOINT "\"http://localhost:$S3_PORT\""
set_env R2_BUCKET '"raidhub-local"'

# The manifest route lists splash images from R2; an empty local S3 bucket is a valid answer.
if ! docker ps --format '{{.Names}}' | grep -qx "$S3_CONTAINER"; then
    docker rm -f "$S3_CONTAINER" >/dev/null 2>&1 || true
    docker run -d --name "$S3_CONTAINER" -p "$S3_PORT:4566" -e SERVICES=s3 \
        public.ecr.aws/localstack/localstack:4.6.0 >/dev/null
    for _ in $(seq 1 30); do
        curl -s "localhost:$S3_PORT/_localstack/health" | grep -q '"s3": "\(available\|running\)"' && break
        sleep 2
    done
    docker exec "$S3_CONTAINER" awslocal s3 mb s3://raidhub-local >/dev/null
fi

if [ ! -f api-keys.json ]; then
    printf '[{"description":"local dev key","origin":"*","key":"%s"}]\n' "$(uuidgen | tr '[:upper:]' '[:lower:]')" > api-keys.json
fi
KEY="$(sed -n 's/.*"key": *"\([^"]*\)".*/\1/p' api-keys.json | head -1)"

PID_FILE="$API_DIR/.local-api.pid"
if [ -f "$PID_FILE" ]; then
    pkill -P "$(cat "$PID_FILE")" 2>/dev/null || true
    kill "$(cat "$PID_FILE")" 2>/dev/null || true
    rm -f "$PID_FILE"
    sleep 1
fi
if lsof -ti ":$API_PORT" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "Port $API_PORT is in use by something this script did not start; set RAIDHUB_LOCAL_API_PORT"
    exit 1
fi
# A supervisor restarts the API if anything kills it, so comparisons are not cut short. It runs from a
# script file so a `pkill -f "bun src/index.ts"` aimed at the API does not match the supervisor too.
SUPERVISOR="$API_DIR/.local-api-supervisor.sh"
cat > "$SUPERVISOR" <<'SUP'
#!/usr/bin/env bash
cd "$(dirname "$0")"
while true; do
    PROD=true bun src/index.ts
    sleep 1
done
SUP
chmod +x "$SUPERVISOR"
nohup "$SUPERVISOR" > "$API_DIR/.local-api.log" 2>&1 &
echo $! > "$PID_FILE"
for _ in $(seq 1 30); do
    curl -s -o /dev/null "localhost:$API_PORT/manifest" && break
    sleep 1
done

STATUS="$(curl -s -o /dev/null -w '%{http_code}' -H "x-api-key: $KEY" "localhost:$API_PORT/manifest")"
[ "$STATUS" = "200" ] || { echo "API /manifest returned $STATUS; see $API_DIR/.local-api.log"; exit 1; }

if [ -d "$WEB_DIR" ]; then
    cat > "$WEB_DIR/.env.local" <<EOF
APP_ENV=local
RAIDHUB_API_URL=http://localhost:$API_PORT
RAIDHUB_API_KEY=$KEY
NEXTAUTH_SECRET=local-dev-secret
NEXTAUTH_URL=http://localhost:3000
EOF
    if [ -n "$BUNGIE_KEY" ]; then
        printf 'BUNGIE_API_KEY=%s\n' "$BUNGIE_KEY" >> "$WEB_DIR/.env.local"
    fi
    OAUTH_ID="${BUNGIE_CLIENT_ID:-$(op read "op://RaidHub/Bungie Local API Key 1/oauth client_id" --account my.1password.com 2>/dev/null || true)}"
    OAUTH_SECRET="${BUNGIE_CLIENT_SECRET:-$(op read "op://RaidHub/Bungie Local API Key 1/oauth client_secret" --account my.1password.com 2>/dev/null || true)}"
    if [ -n "$OAUTH_ID" ] && [ -n "$OAUTH_SECRET" ]; then
        printf 'BUNGIE_CLIENT_ID=%s\nBUNGIE_CLIENT_SECRET=%s\n' "$OAUTH_ID" "$OAUTH_SECRET" >> "$WEB_DIR/.env.local"
    else
        echo "warning: no Bungie OAuth client found; sign-in will not work"
    fi
    echo "Wrote $WEB_DIR/.env.local"
    # The site keeps users, vanity URLs and badges in its own SQLite file; without the tables every
    # profile page fails with "no such table: main.destiny_profile".
    if [ -d "$WEB_DIR/node_modules" ]; then
        (cd "$WEB_DIR" && bunx prisma migrate deploy >/dev/null)
        echo "Applied the Web-App SQLite migrations"
    fi
fi

echo "Local RaidHub API is up on :$API_PORT (from origin/main). API key is in $API_DIR/api-keys.json."
