#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Checks a running stack from this machine: the web front end, the API through it, the login, and
# that the back end can run code in a sandbox container through the socket proxy. Changes nothing.
#
#   scripts/smoke-test.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

front="http://127.0.0.1:$(env_value FRONT_PORT 8080)"
secret="$(env_value GRADER_API_TOKEN '')"
cookies="$(mktemp)"
trap 'rm -f "$cookies"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "ok:   $*"; }

[[ "$(curl -s -o /dev/null -w '%{http_code}' "$front/organizations")" == 200 ]] \
    || fail "the front end does not serve the application"
pass "the front end serves the application"

health="$(curl -sf "$front/api/health")" || fail "the API is not reachable through the front end"
grep -q '"database":true' <<<"$health" || fail "the database is not ready: $health"
grep -q '"sandbox_image":true' <<<"$health" || fail "the sandbox image is not ready: $health"
pass "the API answers through the front end; database and sandbox image ready"

[[ "$(curl -s -o /dev/null -w '%{http_code}' -H 'Content-Type: application/json' \
      -d '{"secret":"not-the-secret"}' "$front/api/session")" == 401 ]] \
    || fail "a wrong secret was not refused"
pass "a wrong secret is refused"

# The secret goes on stdin, not on the command line, where other users could see it.
printf '{"secret": "%s"}' "$secret" | curl -sf -c "$cookies" -o /dev/null \
    -H 'Content-Type: application/json' -H 'X-Requested-With: autograder' \
    --data-binary @- "$front/api/session" || fail "logging in with GRADER_API_TOKEN failed"
grep -q 'HttpOnly' "$cookies" || fail "the session cookie is not HttpOnly"
curl -sf -b "$cookies" "$front/api/organizations" >/dev/null || fail "the session does not work"
pass "logging in gives an HttpOnly session cookie that works"

[[ "$(curl -s -o /dev/null -w '%{http_code}' -b "$cookies" -X POST "$front/api/scores/save")" == 401 ]] \
    || fail "a change without X-Requested-With was accepted"
pass "a change without X-Requested-With is refused"

result="$(compose exec -T back python - <<'PY'
import os, tempfile
from pathlib import Path
from autograder.infrastructure.docker.sandbox import DockerSandbox

folder = Path(tempfile.mkdtemp())
(folder / ".grader").mkdir()
(folder / "main.py").write_text(
    "import socket\nprint('hello', input())\n"
    "try:\n    socket.create_connection(('1.1.1.1', 53), 2)\n    print('network')\n"
    "except OSError:\n    print('no network')\n")
with DockerSandbox(os.environ["SANDBOX_IMAGE"]).open(folder, ".grader") as session:
    print(session.run("python main.py", "sandbox\n", 20).output.strip().replace("\n", " / "))
PY
)" || fail "the back end could not run a sandbox container"
[[ "$result" == "hello sandbox / no network" ]] || fail "unexpected sandbox result: $result"
[[ -z "$(docker ps --all --quiet --filter label=grader.sandbox=1)" ]] \
    || fail "a sandbox container was left behind"
pass "the back end runs code in a sandbox container without network, and removes it"

echo "The stack works."
