#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# First-time preparation on a machine: creates .env from the example (if missing), with random
# values for the administrator secret and the database passwords, and the host folders configured
# in it, with the owners the containers need. Safe to run again: it never changes an existing .env.
#
#   scripts/setup.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

# Letters and digits only: the database password goes into a URL.
random_secret() {
    LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom 2>/dev/null | head -c "${1:-40}" || true
}

if [[ ! -f .env ]]; then
    umask 077
    sed -e "s/^GRADER_API_TOKEN=replace-me$/GRADER_API_TOKEN=$(random_secret 48)/" \
        -e "s/^POSTGRES_PASSWORD=replace-me$/POSTGRES_PASSWORD=$(random_secret 40)/" \
        -e "s/^PGADMIN_PASSWORD=replace-me$/PGADMIN_PASSWORD=$(random_secret 24)/" \
        .env.example > .env
    chmod 600 .env
    echo "Created .env with a random administrator secret and database passwords."
fi

if grep -qE '=(github_pat_)?replace-me$' .env; then
    echo "Still to fill in .env: GITHUB_ORGANIZATIONS and a token for each (docs/deployment.md):"
    grep -nE '=(github_pat_)?replace-me$' .env | cut -d= -f1 | sed -E 's/^([0-9]+):(.*)/  \2 (line \1)/'
fi

postgres_dir="$(env_dir POSTGRES_DATA_DIR ./data/postgres)"
pgadmin_dir="$(env_dir PGADMIN_DATA_DIR ./data/pgadmin)"
backup_dir="$(env_dir BACKUP_DIR ./data/backups)"

mkdir -p "$postgres_dir" "$pgadmin_dir" "$backup_dir"
chmod 700 "$backup_dir"   # dumps hold everything, hidden tests included
# The pgAdmin image runs as uid 5050 and cannot write a folder owned by someone else.
if [[ "$(stat -c %u "$pgadmin_dir")" != "5050" ]]; then
    as_root_in "$pgadmin_dir" chown 5050:5050 /target
fi
# The PostgreSQL image takes ownership of its data folder by itself on the first start.

echo "Data folders ready:"
echo "  PostgreSQL: $postgres_dir"
echo "  pgAdmin:    $pgadmin_dir"
echo "  Backups:    $backup_dir"
echo "Next: fill in the GitHub part of .env, then: docker compose up -d"
