#!/usr/bin/env bash
# Builds the MCP server from a Raid-Hub/API branch and restarts it. Usage: deploy-mcp.sh <branch>
set -euo pipefail

branch="${1:?usage: deploy-mcp.sh <branch>}"
target=/RaidHub/API-env/mcp
export PATH="$HOME/.bun/bin:$PATH"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

git clone --quiet --depth 1 --branch "$branch" git@github.com:Raid-Hub/API.git "$work"
cd "$work/mcp"
bun install --frozen-lockfile
bun run build

rm -rf "$target/dist.new"
cp -r dist "$target/dist.new"
rm -rf "$target/dist.old"
[ -d "$target/dist" ] && mv "$target/dist" "$target/dist.old"
mv "$target/dist.new" "$target/dist"

systemctl restart mcp.service
for _ in 1 2 3 4 5 6 7 8 9 10; do
    if curl -fsS "http://127.0.0.1:$(grep -oP '^PORT=\K[0-9]+' "$target/.env")/healthz" >/dev/null; then
        echo "mcp is healthy"
        exit 0
    fi
    sleep 1
done

echo "mcp did not become healthy; rolling back" >&2
if [ -d "$target/dist.old" ]; then
    rm -rf "$target/dist"
    mv "$target/dist.old" "$target/dist"
    systemctl restart mcp.service
fi
exit 1
