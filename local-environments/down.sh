#!/usr/bin/env bash
# Stops what up.sh started. The database containers are shared with the test suites and stay up.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export ROOT_DIR
# shellcheck source=processes.sh
. "$(dirname "${BASH_SOURCE[0]}")/processes.sh"

stop web; stop auth; stop fake-bungie
if [ -f "$STACK_DIR/api-dir" ]; then
    pid_file="$(cat "$STACK_DIR/api-dir")/.local-api.pid"
    if [ -f "$pid_file" ]; then
        kill_tree "$(cat "$pid_file")"
        rm -f "$pid_file"
    fi
    rm -f "$STACK_DIR/api-dir"
fi
echo "Stopped."
