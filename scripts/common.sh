# SPDX-License-Identifier: AGPL-3.0-or-later
# shellcheck shell=bash
# Shared by the scripts in this folder: run from the repository root and read .env.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# env_value NAME DEFAULT: the value of NAME in .env (the last one wins), or DEFAULT.
# Reads the file instead of sourcing it, so values are never executed as shell code.
env_value() {
    local value=""
    if [[ -f .env ]]; then
        value="$(grep -E "^[[:space:]]*$1=" .env | tail -n 1 | cut -d= -f2- || true)"
        value="${value%\"}"; value="${value#\"}"; value="${value%\'}"; value="${value#\'}"
    fi
    echo "${value:-$2}"
}

# Absolute path of a folder from .env (relative paths are relative to the repository root).
env_dir() {
    local dir
    dir="$(env_value "$1" "$2")"
    [[ "$dir" = /* ]] || dir="$ROOT/${dir#./}"
    echo "$dir"
}

compose() { docker compose "$@"; }

wait_for_postgres() {
    for _ in $(seq 1 60); do
        if compose exec -T postgres pg_isready -U grader -d grader >/dev/null 2>&1; then
            return 0
        fi
        sleep 1
    done
    echo "PostgreSQL did not become ready" >&2
    return 1
}

# Grading containers left by a back end stopped half-way. Compose does not manage them, so
# `docker compose down` leaves them running; the back end removes them on start, these scripts
# on stop.
remove_sandbox_containers() {
    local ids
    ids="$(docker ps --all --quiet --filter label=grader.sandbox=1)"
    if [[ -n "$ids" ]]; then
        # shellcheck disable=SC2086
        docker rm --force --volumes $ids >/dev/null
        echo "Removed $(wc -w <<<"$ids") leftover grading container(s)."
    fi
}

# The data folders belong to the containers' users (PostgreSQL uid 999, pgAdmin uid 5050), so
# changing them needs root. Instead of sudo, these run in a throw-away container of the stack's
# own PostgreSQL image: whoever can use Docker is already root-equivalent on this machine.
root_image() { compose config --images | grep -m1 '^postgres:'; }

# as_root_in DIR COMMAND ARGS...: runs COMMAND as root with DIR mounted at /target.
as_root_in() {
    local dir="$1"; shift
    docker run --rm --quiet --network none --user 0 -v "$dir:/target" --entrypoint "$1" "$(root_image)" "${@:2}"
}

# remove_dir DIR: removes DIR and everything in it, whoever owns it.
remove_dir() {
    local dir="$1"
    as_root_in "$(dirname "$dir")" rm -rf -- "/target/$(basename "$dir")"
}
