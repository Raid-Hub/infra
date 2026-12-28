#!/usr/bin/env bash
# Seeds a signed-in session for a real player into the Web-App local libSQL file, so owner-only features can be driven in a browser.
# This is a seeded session row, not a Bungie login: it does not exercise OAuth.
#
# usage: seed-session.sh <bungie membership id> <destiny membership id>:<membership type>[:primary] ...
# prints the value of the authjs.session-token cookie to set on http://localhost:<port>
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
webapp="${WEBAPP_DIR:-$here/../../Web-App}"  # the checkout whose prisma/raidhub-sqlite.db the site reads
db="$webapp/prisma/raidhub-sqlite.db"
[ -f "$db" ] || { echo "no $db; run: (cd $webapp && bunx prisma migrate deploy)" >&2; exit 1; }

bungie_id="$1"; shift
now="strftime('%Y-%m-%dT%H:%M:%fZ', 'now')"
token="$(uuidgen | tr '[:upper:]' '[:lower:]')"

{
  echo "INSERT OR IGNORE INTO bungie_user (bungie_membership_id, name, updated_at) VALUES ('$bungie_id', 'local-$bungie_id', $now);"
  echo "INSERT OR IGNORE INTO account (id, bungie_membership_id, type, provider, provider_account_id, access_token, expires_at, refresh_token, refresh_expires_at) VALUES ('local-$bungie_id', '$bungie_id', 'oauth', 'bungie', '$bungie_id', 'local-not-a-real-token', 1, 'local-not-a-real-token', 1);"
  echo "UPDATE account SET expires_at = strftime('%s', 'now', '+30 days'), refresh_expires_at = strftime('%s', 'now', '+30 days') WHERE id = 'local-$bungie_id' AND access_token = 'local-not-a-real-token';"
  for spec in "$@"; do
    IFS=: read -r id type primary <<<"$spec"
    echo "INSERT INTO destiny_profile (destiny_membership_id, destiny_membership_type, bungie_membership_id, is_primary, updated_at) VALUES ('$id', $type, '$bungie_id', $([ -n "$primary" ] && echo 1 || echo 0), $now) ON CONFLICT(destiny_membership_id) DO UPDATE SET bungie_membership_id = excluded.bungie_membership_id;"
  done
  echo "INSERT INTO session (id, bungie_membership_id, session_token, expires, updated_at) VALUES ('$token', '$bungie_id', '$token', strftime('%Y-%m-%dT%H:%M:%fZ', 'now', '+30 days'), $now);"
} | sqlite3 "$db"

echo "$token"
