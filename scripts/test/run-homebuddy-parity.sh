#!/usr/bin/env bash
# Run `init` through scripts/homebuddy.sh and scripts/homebuddy.ps1 on equivalent fresh
# workspaces and compare their output, exit codes, created files, and shared networks (root
# capability homebuddy-delivery). Needs Docker and pwsh.
#
# Usage: scripts/test/run-homebuddy-parity.sh
#
# It removes the shared homeBuddy networks before each run so that both scripts create
# them, so it is meant for a CI runner. Outside CI, set HOMEBUDDY_PARITY_LOCAL=1 after
# `homebuddy down`; the last run leaves the networks as `init` creates them.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
networks="homebuddy-edge finanzbuddy-identity calendarbuddy-identity authbuddy-metrics finanzbuddy-metrics calendarbuddy-metrics voicebuddy-identity voicebuddy-metrics voicebuddy-embed calendarbuddy-voice authbuddy-identity"

if [ "${CI:-}" != "true" ] && [ "${HOMEBUDDY_PARITY_LOCAL:-}" != "1" ]; then
    echo "! parity: this test re-creates the shared homeBuddy networks; see the header." >&2
    exit 2
fi

# Pull the helper image first: on a clean machine its pull progress would otherwise appear
# only in the output of the script that runs first.
helper_image="$(sed -n 's/^helper_image="\(.*\)"$/\1/p' "$root/scripts/homebuddy.sh")"
if ! docker pull --quiet "$helper_image" >/dev/null; then
    echo "! parity: cannot pull the helper image of scripts/homebuddy.sh" >&2
    exit 2
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

# A fresh workspace: the root files that `init` reads, and for every service in repos.txt a
# folder with its .env.example that counts as already cloned.
new_workspace() {
    local dir="$1" name
    rm -rf "$dir"
    mkdir -p "$dir/scripts"
    cp "$root/scripts/homebuddy.sh" "$root/scripts/homebuddy.ps1" "$root/scripts/repos.sh" "$root/scripts/repos.ps1" "$dir/scripts/"
    cp "$root/repos.txt" "$root/.env.example" "$root/docker-compose.yml" "$dir/"
    while read -r name _; do
        mkdir -p "$dir/$name/.git"
        cp "$root/$name/.env.example" "$dir/$name/.env.example"
    done < <(grep -v -E '^[[:space:]]*(#|$)' "$root/repos.txt")
}

remove_networks() {
    local network
    for network in $networks; do
        if docker network inspect "$network" >/dev/null 2>&1; then
            docker network rm "$network" >/dev/null || { echo "! parity: cannot remove $network; is homeBuddy running?" >&2; exit 2; }
        fi
    done
}

# Every created file with its content, secrets masked: random .env values, and PEM bodies.
# Line endings and a byte order mark stay visible, so that a difference in them fails.
snapshot() {
    local dir="$1" file
    (
        cd "$dir" || exit 1
        find . -type f ! -path './scripts/*' | LC_ALL=C sort | while read -r file; do
            echo "== $file"
            # Permissions and group, so that both scripts protect the files the same way.
            stat -c 'mode=%a group=%g' "$file"
            case "$file" in
                *.crt)
                    openssl x509 -in "$file" -noout -subject -issuer \
                        -ext subjectAltName,basicConstraints,nameConstraints,keyUsage,extendedKeyUsage
                    ;;
                *.key | *.pem)
                    grep -- '-----' "$file"
                    ;;
                *)
                    sed -E 's/\b[0-9a-f]{64}\b/<secret>/g' "$file" | sed -n 'l'
                    ;;
            esac
        done
    )
}

# The internal flag of every shared network, and the subnet of the identity networks, whose
# subnets are fixed. The engine chooses the other subnets, so they may differ between runs.
network_facts() {
    local network format
    for network in $networks; do
        case "$network" in
            *-identity) format='{{.Internal}} {{range .IPAM.Config}}{{.Subnet}}{{end}}' ;;
            *) format='{{.Internal}}' ;;
        esac
        echo "== network $network $(docker network inspect -f "$format" "$network")"
    done
}

# run SHELL: two `init` runs (fresh, then repeated) on a new workspace at one fixed path.
run() {
    local shell="$1" dir="$work/workspace"
    new_workspace "$dir"
    remove_networks
    : > "$work/$shell.out"
    for _ in 1 2; do
        if [ "$shell" = bash ]; then
            bash "$dir/scripts/homebuddy.sh" init > "$work/pass.out" 2>&1
        else
            pwsh -NoProfile -File "$dir/scripts/homebuddy.ps1" init > "$work/pass.out" 2>&1
        fi
        echo "exit=$?" >> "$work/pass.out"
        tr -d '\r' < "$work/pass.out" >> "$work/$shell.out"
    done
    snapshot "$dir" > "$work/$shell.files"
    network_facts >> "$work/$shell.files"
}

run bash
run pwsh

if ! diff -u "$work/bash.out" "$work/pwsh.out"; then
    echo "! parity: homebuddy.sh and homebuddy.ps1 print different output or exit codes" >&2
    failures=1
fi
if ! diff -u "$work/bash.files" "$work/pwsh.files"; then
    echo "! parity: homebuddy.sh and homebuddy.ps1 create different files or networks" >&2
    failures=1
fi
if [ "$(grep -c '^exit=0$' "$work/bash.out")" -ne 2 ]; then
    echo "! parity: init did not succeed twice:" >&2
    cat "$work/bash.out" >&2
    failures=1
fi

if [ "$failures" -eq 0 ]; then
    cat "$work/bash.out"
    echo "= parity: homebuddy.sh and homebuddy.ps1 behave the same"
fi
exit "$failures"
