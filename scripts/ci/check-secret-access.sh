#!/usr/bin/env bash
# Check that every container can read the files it mounts as secrets, as the user and with the
# extra groups of the Compose configuration (root capability homebuddy-stack). Meaningful on a
# Linux host, where file permissions apply. Run it after `homebuddy init`. Needs Docker and jq.
#
# Usage: scripts/ci/check-secret-access.sh    (COMPOSE_FILE selects other Compose files)
set -uo pipefail

# Git Bash would rewrite the container paths below into Windows paths.
export MSYS_NO_PATHCONV=1

cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 2

if ! command -v jq >/dev/null 2>&1; then
    echo "! secret access: jq is required" >&2
    exit 2
fi

# One line per mounted secret: service|image|user|extra groups|host file|path in the container
mounts="$(docker compose config --format json | jq -r '
    . as $config
    | .services | to_entries[]
    | .key as $name | .value as $service
    | ($service.secrets // [])[]
    | (.target // .source) as $target
    | [$name, $service.image, ($service.user // ""), (($service.group_add // []) | join(" ")),
       ($config.secrets[.source].file // ""),
       (if ($target | startswith("/")) then $target else "/run/secrets/" + $target end)]
    | join("|")')" || exit 2

checked=0
failures=0
while IFS='|' read -r service image user groups file target; do
    [ -n "$file" ] || continue
    options=(--rm --network none --entrypoint cat)
    if [ -n "$user" ]; then
        options+=(--user "$user")
    fi
    for group in $groups; do
        options+=(--group-add "$group")
    done
    checked=$((checked + 1))
    if error="$(docker run "${options[@]}" -v "$file:$target:ro" "$image" "$target" </dev/null 2>&1 >/dev/null)"; then
        echo "= secret access: $service reads $target"
    else
        echo "! secret access: $service cannot read $target: $(printf '%s' "$error" | tail -n 1)" >&2
        failures=$((failures + 1))
    fi
done <<< "$(printf '%s' "$mounts" | tr -d '\r')"

if [ "$checked" -eq 0 ]; then
    echo "! secret access: no service mounts a secret file" >&2
    exit 2
fi
[ "$failures" -eq 0 ]
