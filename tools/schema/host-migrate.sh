#!/usr/bin/env bash
# Runs on the production host as root, fed over ssh by CI so it is exactly the merged copy.
# goose runs as the local postgres user over the socket, so no database credential exists in CI.
#
#   pending   prints live_version=N and pending=true|false
#   up        applies every pending Postgres migration
set -euo pipefail

dir=/opt/raidhub/migrations/postgres
dsn="host=/var/run/postgresql dbname=raidhub user=postgres"

goose() {
  runuser -u postgres -- /usr/local/bin/goose -dir "$dir" postgres "$dsn" "$@"
}

case "${1:-}" in
  pending)
    status="$(goose status 2>&1)" || { echo "$status" >&2; exit 1; }
    version="$(goose version 2>&1 | sed -n 's/.*version \([0-9][0-9]*\).*/\1/p')"
    [ -n "$version" ] || { echo "could not read the goose version" >&2; exit 1; }
    echo "live_version=$version"
    if grep -q 'Pending' <<<"$status"; then echo "pending=true"; else echo "pending=false"; fi
    ;;
  up)
    goose up
    ;;
  *)
    echo "usage: host-migrate.sh pending|up" >&2
    exit 64
    ;;
esac
