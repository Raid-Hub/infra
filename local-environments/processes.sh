# shellcheck shell=bash
# Sourced by up.sh and down.sh. A pid file records the start time too, so a reused pid is never killed.
STACK_DIR="${RAIDHUB_STACK_DIR:-$ROOT_DIR/.local-stack}"

kill_tree() {
    local child
    for child in $(pgrep -P "$1" || true); do kill_tree "$child"; done
    kill "$1" 2>/dev/null || true
}

remember() { printf '%s\n%s\n' "$2" "$(ps -o lstart= -p "$2")" > "$STACK_DIR/$1.pid"; }

stop() {
    local file="$STACK_DIR/$1.pid" pid started
    [ -f "$file" ] || return 0
    { IFS= read -r pid; IFS= read -r started; } < "$file"
    if [ "$(ps -o lstart= -p "$pid" 2>/dev/null)" = "$started" ]; then kill_tree "$pid"; fi
    rm -f "$file"
}
