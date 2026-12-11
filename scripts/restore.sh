#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Restores a dump made by backup.sh, replacing the current state of the service.
#
#   scripts/restore.sh data/backups/grader-20261110-030000Z.dump
#   scripts/restore.sh <dump> --yes     # without asking (for automation)
#
# Backs up the current state first (in case the dump is not the one you meant), stops the back
# end, empties the database, restores the dump and starts everything again; the back end resumes
# from the restored state (queued jobs, pending scores, watch settings...).
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

file="${1:-}"
if [[ -z "$file" || ! -f "$file" ]]; then
    echo "Usage: scripts/restore.sh <dump made by backup.sh> [--yes]" >&2
    exit 2
fi
if [[ "${2:-}" != "--yes" ]]; then
    read -r -p "This replaces the current state of the service with $file. Continue? [y/N] " answer
    [[ "$answer" =~ ^[yY]$ ]] || { echo "Cancelled."; exit 1; }
fi

compose up -d postgres
wait_for_postgres
echo "Backing up the current state first:"
"$ROOT/scripts/backup.sh"
compose stop front back 2>/dev/null || true
# Everything goes, not only what the dump holds, so that nothing newer survives the restore.
compose exec -T postgres psql -U grader -d grader -v ON_ERROR_STOP=1 -q \
    -c 'SET client_min_messages = warning' -c 'DROP SCHEMA public CASCADE' -c 'CREATE SCHEMA public AUTHORIZATION grader'
compose exec -T postgres pg_restore -U grader -d grader --no-owner --exit-on-error \
    --single-transaction < "$file"
compose up -d
echo "Restored from $file"
