#!/usr/bin/env bash
# Starts the whole site locally with a sign-in that needs no Bungie account: database, API, a fake
# Bungie, the Auth worker and the website, then signs in once to prove the chain works.
#
# usage: up.sh            sign-in through the Auth service (NEW_AUTH_ENABLED=true)
#        up.sh --legacy   Auth.js sign-in mode, with a seeded session cookie instead of the fake
set -euo pipefail

INFRA_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOT_DIR="$(cd "$INFRA_DIR/.." && pwd)"
HERE="$INFRA_DIR/local-environments"
# shellcheck source=/dev/null
. "$HERE/processes.sh"

MODE=new
case "${1:-}" in
    --legacy) MODE=legacy ;;
    "") ;;
    *) echo "usage: up.sh [--legacy]"; exit 1 ;;
esac

export PATH="$PATH:$HOME/go/bin"
export RAIDHUB_WEB_DIR="${RAIDHUB_WEB_DIR:-$ROOT_DIR/Web-App}"
export RAIDHUB_API_DIR="${RAIDHUB_API_DIR:-$ROOT_DIR/API-local}"
export RAIDHUB_LOCAL_API_PORT="${RAIDHUB_LOCAL_API_PORT:-8100}"
AUTH_REPO="${RAIDHUB_AUTH_REPO:-$ROOT_DIR/Auth}"
AUTH_DIR="${RAIDHUB_AUTH_DIR:-$ROOT_DIR/Auth-local}"
WEB_DIR="$RAIDHUB_WEB_DIR"
WEB_PORT="${RAIDHUB_LOCAL_WEB_PORT:-3000}"
AUTH_PORT="${RAIDHUB_LOCAL_AUTH_PORT:-8430}"
FAKE_BUNGIE_PORT="${RAIDHUB_LOCAL_BUNGIE_PORT:-8431}"
WEB_URL="http://localhost:$WEB_PORT"
AUTH_URL="http://127.0.0.1:$AUTH_PORT"
BUNGIE_URL="http://127.0.0.1:$FAKE_BUNGIE_PORT"

[ -d "$WEB_DIR" ] || { echo "Missing Web-App checkout at $WEB_DIR"; exit 1; }
mkdir -p "$STACK_DIR"
chmod 700 "$STACK_DIR"

stop web; stop auth; stop fake-bungie
for port in "$WEB_PORT" "$AUTH_PORT" "$FAKE_BUNGIE_PORT"; do
    if lsof -ti ":$port" -sTCP:LISTEN >/dev/null 2>&1; then
        echo "Port $port is in use by something this script did not start:"
        lsof -nP -iTCP:"$port" -sTCP:LISTEN
        exit 1
    fi
done

wait_for() {
    for _ in $(seq 1 90); do
        curl -s -o /dev/null "$2" && return 0
        sleep 1
    done
    echo "$1 did not answer at $2; see $STACK_DIR/$1.log"
    exit 1
}

(cd "$WEB_DIR" && bun install --frozen-lockfile >/dev/null && bunx prisma generate >/dev/null)
# backend.sh rewrites .env.local, so keep a hand-written one. A file this script wrote carries the marker.
MARKER="# written by local-environments/up.sh"
if [ -f "$WEB_DIR/.env.local" ] && ! grep -qxF "$MARKER" "$WEB_DIR/.env.local"; then
    cp "$WEB_DIR/.env.local" "$WEB_DIR/.env.local.bak"
fi

# The API inherits these and then accepts tokens from the local Auth worker.
if [ "$MODE" = new ]; then
    export AUTH_ISSUER="$AUTH_URL" AUTH_JWKS_URL="$AUTH_URL/.well-known/jwks.json"
fi
"$HERE/backend.sh"
printf '%s\n' "$RAIDHUB_API_DIR" > "$STACK_DIR/api-dir"

set_web_env() {
    perl -ni -e "print unless /^$1=/" "$WEB_DIR/.env.local"
    printf '%s=%s\n' "$1" "$2" >> "$WEB_DIR/.env.local"
}
set_web_env NEXTAUTH_URL "$WEB_URL"
set_web_env RAIDHUB_CLIENT_SECRET "$(sed -n 's/^CLIENT_SECRET=//p' "$RAIDHUB_API_DIR/.env")"
echo "$MARKER" >> "$WEB_DIR/.env.local"
# The site refuses to start without these, even where the fake means they are never used.
for name in BUNGIE_API_KEY BUNGIE_CLIENT_ID BUNGIE_CLIENT_SECRET; do
    grep -q "^$name=." "$WEB_DIR/.env.local" || set_web_env "$name" local-fake
done

(cd "$WEB_DIR" && bunx prisma migrate deploy >/dev/null)
PLAYER_TOKEN="$(WEBAPP_DIR="$WEB_DIR" "$HERE/seed-session.sh" 9010 4611686018488107374:3:primary)"
WEBAPP_DIR="$WEB_DIR" "$HERE/seed-session.sh" 20000002 4611686018400000002:3:primary >/dev/null

if [ "$MODE" = new ]; then
    git -C "$AUTH_REPO" fetch origin main -q
    if [ -d "$AUTH_DIR" ]; then
        git -C "$AUTH_DIR" checkout -q --detach origin/main
    else
        git -C "$AUTH_REPO" worktree add -q --detach "$AUTH_DIR" origin/main
    fi
    (cd "$AUTH_DIR" && bun install --frozen-lockfile >/dev/null)
    cp "$HERE/auth-local.ts" "$AUTH_DIR/.auth-local.ts"

    # A real key lets the sign-in page look up any player that is pasted into it.
    LOOKUP_KEY="$(sed -n 's/^BUNGIE_API_KEY=//p' "$WEB_DIR/.env.local" | tr -d '"')"
    [ "$LOOKUP_KEY" != local-fake ] || LOOKUP_KEY=""
    BUNGIE_API_KEY="$LOOKUP_KEY" WEBAPP_DIR="$WEB_DIR" \
    BUNGIE_REDIRECT_URI="$AUTH_URL/callback" FAKE_BUNGIE_PORT="$FAKE_BUNGIE_PORT" \
        nohup bun "$HERE/fake-bungie.ts" > "$STACK_DIR/fake-bungie.log" 2>&1 &
    remember fake-bungie $!
    wait_for fake-bungie "$BUNGIE_URL"

    cd "$AUTH_DIR"
    AUTH_STATE_DIR="$STACK_DIR" AUTH_PORT="$AUTH_PORT" FAKE_BUNGIE_URL="$BUNGIE_URL" \
        WEB_REDIRECT_URI="$WEB_URL/api/auth/new/callback" \
        nohup bun .auth-local.ts > "$STACK_DIR/auth.log" 2>&1 &
    remember auth $!
    wait_for auth "$AUTH_URL/healthz"

    set_web_env NEW_AUTH_ENABLED true
    set_web_env AUTH_ISSUER "$AUTH_URL"
    set_web_env AUTH_CLIENT_ID "$(cat "$STACK_DIR/web-client-id")"
    set_web_env AUTH_REDIRECT_URI "$WEB_URL/api/auth/new/callback"
fi

cd "$WEB_DIR"
# The site keeps "no such vanity" on disk for ten minutes, which would outlive the seeding above.
rm -rf .next/cache/fetch-cache
nohup bunx next dev -p "$WEB_PORT" > "$STACK_DIR/web.log" 2>&1 &
remember web $!
wait_for web "$WEB_URL/api/auth/session"

if [ "$MODE" = new ]; then
    WEB_URL="$WEB_URL" API_URL="http://localhost:$RAIDHUB_LOCAL_API_PORT" \
        API_KEY="$(sed -n 's/^RAIDHUB_API_KEY=//p' "$WEB_DIR/.env.local")" \
        bun "$HERE/sign-in-check.ts"
    echo "Up. Open $WEB_URL and sign in; the fake Bungie page offers a player and an admin."
else
    echo "Up at $WEB_URL. Signed-in session for the player; run this in the browser console on that origin:"
    echo "  document.cookie = \"authjs.session-token=$PLAYER_TOKEN; path=/\""
fi
echo "No raid data yet, or a red status banner? Run $HERE/data.sh (needs a Bungie API key)."
echo "Logs: $STACK_DIR. Stop with: $HERE/down.sh"
