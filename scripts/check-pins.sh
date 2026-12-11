#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Fails if an image of the stack is not pinned: ours by version (x.y.z), the others by digest.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

status=0
while read -r image; do
    if [[ "$image" =~ ^ghcr\.io/dit-upm/[a-z0-9-]+:[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
       [[ "$image" =~ @sha256:[0-9a-f]{64}$ ]]; then
        echo "pinned:     $image"
    else
        echo "NOT PINNED: $image" >&2
        status=1
    fi
done < <(compose --profile admin config --images | sort -u)
exit "$status"
