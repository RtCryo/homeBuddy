#!/usr/bin/env bash
# Start, stop, and inspect every homeBuddy container on this machine.
#
# Usage: scripts/homebuddy.sh <command>
#   init     prepare the machine without starting containers
#   up       run init, then start the whole stack and wait until it is healthy;
#            up --build also builds every application component from the working trees
#   down     stop and remove the containers; volumes, networks, and secrets stay
#   status   show each container's state and health, and the UI addresses
#
# scripts/homebuddy.ps1 is the equivalent implementation for Windows PowerShell
# 5.1 and PowerShell 7. Both print the same messages and exit with the same codes;
# change them in the same commit.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
compose_file="$root/docker-compose.yml"
build_file="$root/docker-compose.build.yml"
env_file="$root/.env"
min_compose_major=2
min_compose_minor=20

# Pinned helper image: OpenSSL for random values, certificates, and volume copies.
# Every step that needs OpenSSL runs in it with --network none (design decision 4).
helper_image="alpine/openssl:3.5.10@sha256:397a274428e17bcddd5c4b3a9d8d7ae8c37fe478ccba90456c4e2354153f86b0"

# The group of the key files that containers mount. On a Linux host a non-root container
# cannot read a file that only the host user may read, so the Compose files give exactly
# those containers this group (group_add) and `init` lets the group read the files.
secrets_gid=52000

die() {
    echo "! $1" >&2
    exit 1
}

require_docker() {
    if ! docker info >/dev/null 2>&1; then
        die "Docker is not reachable. Start the Docker engine (Rancher Desktop) and run the command again."
    fi
    local version
    version="$(docker compose version --short 2>/dev/null)"
    if ! [[ "$version" =~ ^v?([0-9]+)\.([0-9]+) ]]; then
        die "Docker Compose is not available. Install Compose $min_compose_major.$min_compose_minor or later."
    fi
    local major="${BASH_REMATCH[1]}" minor="${BASH_REMATCH[2]}"
    if [ "$major" -lt "$min_compose_major" ] || { [ "$major" -eq "$min_compose_major" ] && [ "$minor" -lt "$min_compose_minor" ]; }; then
        die "Docker Compose $version is too old. Install Compose $min_compose_major.$min_compose_minor or later."
    fi
}

# env_value FILE KEY DEFAULT: the last value of KEY in FILE, or DEFAULT when the
# file, the key, or the value is missing.
env_value() {
    local file="$1" key="$2" default="$3" line value=""
    if [ -f "$file" ]; then
        line="$(grep -E "^${key}=" "$file" | tail -n 1 | tr -d '\r')"
        value="${line#*=}"
    fi
    if [ -n "$value" ]; then
        printf '%s\n' "$value"
    else
        printf '%s\n' "$default"
    fi
}

# --- .env files -----------------------------------------------------------------

# generated: the values of the last generate_secrets call, in order.
generated=()

# generate_secrets COUNT: fills the array generated with COUNT random values of
# 256 bits each, written as 64 hexadecimal characters.
generate_secrets() {
    local count="$1" output line
    generated=()
    if [ "$count" -eq 0 ]; then
        return 0
    fi
    output="$(docker run --rm --network none --entrypoint sh "$helper_image" \
        -c "i=0; while [ \$i -lt $count ]; do openssl rand -hex 32; i=\$((i + 1)); done" </dev/null)" \
        || die "Could not generate secrets with the helper image."
    while IFS= read -r line; do
        if ! [[ "$line" =~ ^[0-9a-f]{64}$ ]]; then
            die "The helper image returned an unexpected value while generating secrets."
        fi
        generated+=("$line")
    done <<< "$output"
    if [ "${#generated[@]}" -ne "$count" ]; then
        die "The helper image returned ${#generated[@]} secrets, expected $count."
    fi
}

# is_secret_key KEY: keys that hold a password, key, secret, or token.
is_secret_key() {
    [[ "$1" =~ (PASSWORD|SECRET|KEY|TOKEN) ]]
}

# weak_value VALUE: the placeholder values that homeBuddy must not run with.
weak_value() {
    case "$1" in
        change-me | minioadmin | finanzbuddy | replace-with-a-strong-internal-api-key) return 0 ;;
        *) return 1 ;;
    esac
}

# read_example FILE: fills example_keys and example_values with the KEY=VALUE lines of
# FILE, in order. Comments and blank lines are skipped; carriage returns are removed.
read_example() {
    local file="$1" line
    example_keys=()
    example_values=()
    while IFS= read -r line || [ -n "$line" ]; do
        line="${line%$'\r'}"
        case "$line" in
            '' | '#'*) ;;
            *=*)
                example_keys+=("${line%%=*}")
                example_values+=("${line#*=}")
                ;;
        esac
    done < "$file"
}

# create_env EXAMPLE TARGET LABEL: copies EXAMPLE to TARGET, replacing every line
# KEY=@generate with a generated value. Written as UTF-8 without BOM, LF endings.
create_env() {
    local example="$1" target="$2" label="$3" line next=0 count=0 value out="$2.tmp"
    for value in "${example_values[@]}"; do
        if [ "$value" = "@generate" ]; then
            count=$((count + 1))
        fi
    done
    generate_secrets "$count"
    : > "$out"
    while IFS= read -r line || [ -n "$line" ]; do
        line="${line%$'\r'}"
        if [[ "$line" =~ ^[A-Za-z_][A-Za-z0-9_]*=@generate$ ]]; then
            line="${line%%=*}=${generated[$next]}"
            next=$((next + 1))
        fi
        printf '%s\n' "$line" >> "$out"
    done < "$example"
    mv "$out" "$target"
    chmod 600 "$target" 2>/dev/null || true
    echo "+ $label: created .env ($count generated secrets)"
}

# append_missing TARGET LABEL: appends the example keys that TARGET lacks. Existing
# lines are never rewritten.
append_missing() {
    local target="$1" label="$2" i key value present
    present="$(tr -d '\r' < "$target")"
    local -a missing_keys=() missing_values=()
    for i in "${!example_keys[@]}"; do
        key="${example_keys[$i]}"
        if ! grep -q -E "^${key}=" <<< "$present"; then
            missing_keys+=("$key")
            missing_values+=("${example_values[$i]}")
        fi
    done
    if [ "${#missing_keys[@]}" -eq 0 ]; then
        echo "= $label: .env is up to date"
        return 0
    fi
    local count=0
    for value in "${missing_values[@]}"; do
        if [ "$value" = "@generate" ]; then
            count=$((count + 1))
        fi
    done
    generate_secrets "$count"
    if [ -n "$(tail -c 1 "$target")" ]; then
        printf '\n' >> "$target"
    fi
    local next=0
    for i in "${!missing_keys[@]}"; do
        value="${missing_values[$i]}"
        if [ "$value" = "@generate" ]; then
            value="${generated[$next]}"
            next=$((next + 1))
        fi
        printf '%s=%s\n' "${missing_keys[$i]}" "$value" >> "$target"
    done
    echo "+ $label: appended ${#missing_keys[@]} missing keys to .env"
}

# marked_secret KEY: the .env.example read last marks KEY with @generate.
marked_secret() {
    local i
    for i in "${!example_keys[@]}"; do
        if [ "${example_keys[$i]}" = "$1" ] && [ "${example_values[$i]}" = "@generate" ]; then
            return 0
        fi
    done
    return 1
}

# warn_weak TARGET LABEL: names every secret key of TARGET that still holds a known
# placeholder. A key is secret by its name or by its @generate marker in the example.
# The value is never printed and never changed.
warn_weak() {
    local target="$1" label="$2" line key value
    while IFS= read -r line || [ -n "$line" ]; do
        line="${line%$'\r'}"
        if [[ "$line" =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; then
            key="${BASH_REMATCH[1]}"
            value="${BASH_REMATCH[2]}"
            if { is_secret_key "$key" || marked_secret "$key"; } && weak_value "$value"; then
                echo "~ $label: $key holds a known placeholder value; replace it (the value is not shown)"
            fi
        fi
    done < "$target"
}

# sync_env DIRECTORY LABEL: creates DIRECTORY/.env from its .env.example, or completes
# an existing .env, then warns about placeholder secrets.
sync_env() {
    local dir="$1" label="$2"
    local example="$dir/.env.example" target="$dir/.env"
    if [ ! -f "$example" ]; then
        echo "~ $label: no .env.example, skipped"
        return 0
    fi
    read_example "$example"
    if [ -f "$target" ]; then
        append_missing "$target" "$label"
    else
        create_env "$example" "$target" "$label"
    fi
    warn_weak "$target" "$label"
}

# prepare_env: the root .env and the .env of every service repository in repos.txt.
prepare_env() {
    sync_env "$root" "root"
    local name
    while read -r name _; do
        sync_env "$root/$name" "$name"
    done < <(grep -v -E '^[[:space:]]*(#|$)' "$root/repos.txt")
}

# --- secrets and certificates ---------------------------------------------------

# Script templates for the helper image. Placeholders (@NAME@) are replaced by the
# host; the script is sent on stdin, so keys never appear on a command line.
# Results are printed between "@@FILE name" and "@@END" lines.
IFS= read -r -d '' template_signing_key <<'HB_TEMPLATE' || true
set -eu
mkdir -p /tmp/w && cd /tmp/w
emit() { echo "@@FILE $1"; cat "$1"; echo "@@END"; }
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out auth-signing-key.pem >&2
emit auth-signing-key.pem
HB_TEMPLATE

IFS= read -r -d '' template_ca <<'HB_TEMPLATE' || true
set -eu
mkdir -p /tmp/w && cd /tmp/w
emit() { echo "@@FILE $1"; cat "$1"; echo "@@END"; }
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out ca.key >&2
openssl req -new -x509 -key ca.key -sha256 -days 3650 -subj '/CN=homeBuddy local CA' -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' -addext 'keyUsage=critical,keyCertSign,cRLSign' -addext 'subjectKeyIdentifier=hash' -addext 'nameConstraints=critical,permitted;DNS:@DOMAIN@,permitted;DNS:localhost' -out ca.crt >&2
emit ca.key
emit ca.crt
HB_TEMPLATE

IFS= read -r -d '' template_server <<'HB_TEMPLATE' || true
set -eu
mkdir -p /tmp/w && cd /tmp/w
emit() { echo "@@FILE $1"; cat "$1"; echo "@@END"; }
cat > ca.key <<'HB_EOF'
@CA_KEY@
HB_EOF
cat > ca.crt <<'HB_EOF'
@CA_CRT@
HB_EOF
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out server.key >&2
openssl req -new -key server.key -subj '/CN=homeBuddy' -out server.csr >&2
cat > ext.cnf <<'HB_EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid
subjectAltName=@SAN@
HB_EOF
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 397 -sha256 -extfile ext.cnf -out server.crt >&2
openssl verify -CAfile ca.crt server.crt >&2
emit server.key
emit server.crt
HB_TEMPLATE

IFS= read -r -d '' template_inspect_server <<'HB_TEMPLATE' || true
set -u
mkdir -p /tmp/w && cd /tmp/w
cat > server.crt <<'HB_EOF'
@CERT@
HB_EOF
if openssl x509 -in server.crt -noout -checkend 2592000 >/dev/null 2>&1; then echo fresh=1; else echo fresh=0; fi
openssl x509 -in server.crt -noout -ext subjectAltName 2>/dev/null | tr ',' '\n' | sed -n 's/^ *DNS:/san=/p'
HB_TEMPLATE

IFS= read -r -d '' template_inspect_ca <<'HB_TEMPLATE' || true
set -u
mkdir -p /tmp/w && cd /tmp/w
cat > ca.crt <<'HB_EOF'
@CERT@
HB_EOF
openssl x509 -in ca.crt -noout -ext nameConstraints 2>/dev/null | tr ',' '\n' | sed -n 's/^ *DNS:/permitted=/p'
HB_TEMPLATE

# run_helper SCRIPT: runs SCRIPT with sh in the helper image without network access and
# prints its stdout. The helper's stderr is shown only when the helper fails.
run_helper() {
    local script="$1" output errors status
    errors="$(mktemp)"
    output="$(printf '%s\n' "$script" | docker run --rm -i --network none --entrypoint sh "$helper_image" -s 2>"$errors")"
    status=$?
    if [ "$status" -ne 0 ]; then
        cat "$errors" >&2
        rm -f "$errors"
        die "The helper image failed; see the messages above."
    fi
    rm -f "$errors"
    printf '%s\n' "$output"
}

# write_blocks OUTPUT DIRECTORY: writes every "@@FILE name" block of OUTPUT to
# DIRECTORY/name.new. The caller moves the files into place once all are written.
write_blocks() {
    local output="$1" dir="$2" line name=""
    while IFS= read -r line; do
        case "$line" in
            '@@FILE '*)
                name="${line#@@FILE }"
                : > "$dir/$name.new"
                ;;
            '@@END')
                name=""
                ;;
            *)
                if [ -n "$name" ]; then
                    printf '%s\n' "$line" >> "$dir/$name.new"
                fi
                ;;
        esac
    done <<< "$output"
}

# commit_secret DIRECTORY NAME: makes DIRECTORY/NAME.new the secret NAME, readable by the
# host user only where the file system supports it.
commit_secret() {
    local dir="$1" name="$2"
    [ -s "$dir/$name.new" ] || die "The helper image did not return $name."
    chmod 600 "$dir/$name.new" 2>/dev/null || true
    mv "$dir/$name.new" "$dir/$name"
}

# valid_domain DOMAIN: a DNS name of at least two labels, lowercase letters, digits, and hyphens.
valid_domain() {
    [[ "$1" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$ ]]
}

# expected_names DOMAIN: the ten host names that Traefik serves, one per line.
expected_names() {
    local domain="$1" host suffix
    for host in finanz calendar voice auth monitoring; do
        for suffix in "$domain" localhost; do
            printf '%s.%s\n' "$host" "$suffix"
        done
    done | LC_ALL=C sort
}

# ensure_signing_key: authBuddy's JWT signing key, generated only when it is missing.
ensure_signing_key() {
    local service="$root/authBuddy" key="$root/authBuddy/secrets/auth-signing-key.pem"
    if [ ! -d "$service" ]; then
        echo "~ authBuddy: not cloned, signing key skipped"
        return 0
    fi
    if [ -f "$key" ]; then
        echo "= authBuddy: signing key present"
        return 0
    fi
    mkdir -p "$service/secrets"
    chmod 700 "$service/secrets" 2>/dev/null || true
    write_blocks "$(run_helper "$template_signing_key")" "$service/secrets"
    commit_secret "$service/secrets" auth-signing-key.pem
    echo "+ authBuddy: created the signing key"
}

# ca_permits DOMAIN CA_FILE: true when the CA's name constraints cover DOMAIN. When the
# helper fails, that is unknown, so the script stops instead of replacing the CA.
ca_permits() {
    local domain="$1" ca_file="$2" script output name
    script="${template_inspect_ca/@CERT@/$(cat "$ca_file")}"
    output="$(run_helper "$script")" || exit 1
    while IFS= read -r name; do
        if [ "$domain" = "$name" ] || [[ "$domain" == *".$name" ]]; then
            return 0
        fi
    done < <(sed -n 's/^permitted=//p' <<< "$output")
    return 1
}

# server_matches DOMAIN CERT_FILE: true when the certificate is valid for at least 30 more
# days and its DNS names are exactly the ten expected names. Stops when the helper fails.
server_matches() {
    local domain="$1" cert="$2" script output actual
    script="${template_inspect_server/@CERT@/$(cat "$cert")}"
    output="$(run_helper "$script")" || exit 1
    if ! grep -q -x 'fresh=1' <<< "$output"; then
        return 1
    fi
    actual="$(sed -n 's/^san=//p' <<< "$output" | LC_ALL=C sort)"
    [ "$actual" = "$(expected_names "$domain")" ]
}

# ensure_tls DOMAIN: the homeBuddy CA and the server certificate under secrets/tls.
# A CA whose name constraints do not cover DOMAIN is replaced, and the server
# certificate is then always reissued, because the old one has the old CA's signature.
ensure_tls() {
    local domain="$1" dir="$root/secrets/tls" script san_list="" host suffix
    local have_ca=0 ca_created=0 had_server=0
    mkdir -p "$dir"
    chmod 700 "$dir" 2>/dev/null || true

    if [ -f "$dir/ca.key" ] && [ -f "$dir/ca.crt" ]; then
        if ca_permits "$domain" "$dir/ca.crt"; then
            have_ca=1
        else
            echo "~ TLS: $domain is outside the name constraints of the existing CA; a new CA is created. Import secrets/tls/homebuddy-ca.crt again on every device."
        fi
    fi
    if [ "$have_ca" -eq 0 ]; then
        write_blocks "$(run_helper "${template_ca/@DOMAIN@/$domain}")" "$dir"
        commit_secret "$dir" ca.key
        commit_secret "$dir" ca.crt
        ca_created=1
        echo "+ TLS: created the homeBuddy CA"
    fi

    if [ "$ca_created" -eq 0 ] && [ -f "$dir/server.crt" ] && [ -f "$dir/server.key" ] && server_matches "$domain" "$dir/server.crt"; then
        echo "= TLS: certificates are up to date"
    else
        [ -f "$dir/server.crt" ] && had_server=1
        for host in finanz calendar voice auth monitoring; do
            for suffix in "$domain" localhost; do
                san_list+="DNS:$host.$suffix,"
            done
        done
        san_list="${san_list%,}"
        script="${template_server/@CA_KEY@/$(cat "$dir/ca.key")}"
        script="${script/@CA_CRT@/$(cat "$dir/ca.crt")}"
        script="${script/@SAN@/$san_list}"
        write_blocks "$(run_helper "$script")" "$dir"
        commit_secret "$dir" server.key
        commit_secret "$dir" server.crt
        if [ "$had_server" -eq 1 ]; then
            echo "+ TLS: renewed the server certificate"
        else
            echo "+ TLS: issued the server certificate"
        fi
    fi
    cmp -s "$dir/ca.crt" "$dir/homebuddy-ca.crt" 2>/dev/null || cp "$dir/ca.crt" "$dir/homebuddy-ca.crt"

    # A label of Traefik in docker-compose.yml: `up` recreates it when the certificate changed.
    HOMEBUDDY_TLS_CERTIFICATE="$({ sha256sum || shasum -a 256; } 2>/dev/null < "$dir/server.crt" | cut -c1-64)"
    export HOMEBUDDY_TLS_CERTIFICATE
}

# ensure_socket_gid: DOCKER_SOCKET_GID, the group of the Docker socket as the engine sees
# it, read through a one-off helper and appended to the root .env when missing.
ensure_socket_gid() {
    local gid
    if grep -q -E '^DOCKER_SOCKET_GID=' "$env_file" 2>/dev/null; then
        echo "= host: DOCKER_SOCKET_GID present"
        return 0
    fi
    # MSYS_NO_PATHCONV stops Git Bash from rewriting the socket path into a Windows path.
    gid="$(MSYS_NO_PATHCONV=1 docker run --rm --network none -v /var/run/docker.sock:/var/run/docker.sock:ro \
        --entrypoint sh "$helper_image" -c 'stat -c %g /var/run/docker.sock' </dev/null)" \
        || die "Could not read the group of the Docker socket."
    if ! [[ "$gid" =~ ^[0-9]+$ ]]; then
        die "The Docker socket group is not a number."
    fi
    if [ -s "$env_file" ] && [ -n "$(tail -c 1 "$env_file")" ]; then
        printf '\n' >> "$env_file"
    fi
    printf 'DOCKER_SOCKET_GID=%s\n' "$gid" >> "$env_file"
    echo "+ host: DOCKER_SOCKET_GID=$gid appended to .env"
}

# create_network NAME [SUBNET]: an internal network with the homeBuddy label.
create_network() {
    local name="$1" subnet="${2:-}"
    local options=(--internal --label org.homebuddy.managed=true)
    if [ -z "$subnet" ]; then
        docker network create "${options[@]}" "$name" >/dev/null \
            || die "Could not create the network $name."
    else
        docker network create "${options[@]}" --subnet "$subnet" "$name" >/dev/null \
            || die "Could not create the network $name with the subnet $subnet. If another Docker network uses that range, remove it and run the command again."
    fi
}

# ensure_network NAME [SUBNET]: the shared networks of design decision 2. A missing network is
# created. An internal network with the wanted subnet (any subnet when none is given) is
# accepted as it is. Another one is re-created when it has no containers attached, and
# otherwise the script stops with instructions.
ensure_network() {
    local name="$1" subnet="${2:-}" internal current="" attached problem repair
    if ! docker network inspect "$name" >/dev/null 2>&1; then
        create_network "$name" "$subnet"
        echo "+ network $name: created"
        return 0
    fi
    internal="$(docker network inspect -f '{{.Internal}}' "$name")"
    if [ -n "$subnet" ]; then
        current="$(docker network inspect -f '{{range .IPAM.Config}}{{.Subnet}}{{end}}' "$name")"
    fi
    if [ "$internal" != "true" ]; then
        problem="is not internal"
        repair="as internal"
    elif [ "$current" != "$subnet" ]; then
        problem="does not have the subnet $subnet"
        repair="with the subnet $subnet"
    else
        echo "= network $name: present"
        return 0
    fi
    attached="$(docker network inspect -f '{{len .Containers}}' "$name")"
    if [ "$attached" -gt 0 ]; then
        die "Network $name $problem and has $attached containers attached. Stop them, list them with 'docker network inspect $name', and run the command again."
    fi
    docker network rm "$name" >/dev/null || die "Could not remove the network $name."
    create_network "$name" "$subnet"
    echo "+ network $name: re-created $repair"
}

# ensure_networks: every shared network that Compose needs as an external network. The identity
# networks have fixed subnets: authBuddy trusts forwarded client addresses only from
# 172.16.0.0/12, and Docker may otherwise pick a 192.168.x range. Docker's default address
# pools do not include 172.16.0.0/16.
ensure_networks() {
    ensure_network homebuddy-edge
    ensure_network finanzbuddy-identity 172.16.101.0/24
    ensure_network calendarbuddy-identity 172.16.102.0/24
    ensure_network authbuddy-metrics
    ensure_network finanzbuddy-metrics
    ensure_network calendarbuddy-metrics
    ensure_network voicebuddy-identity 172.16.103.0/24
    ensure_network voicebuddy-metrics
    ensure_network voicebuddy-embed
    ensure_network calendarbuddy-voice
    ensure_network authbuddy-identity 172.16.104.0/24
}

# prepare_secrets: the signing key and the certificates, after the .env files exist.
prepare_secrets() {
    local domain
    domain="$(env_value "$env_file" HOMEBUDDY_DOMAIN homebuddy.home.arpa)"
    if ! valid_domain "$domain"; then
        die "HOMEBUDDY_DOMAIN in .env is not a valid DNS name."
    fi
    ensure_signing_key
    ensure_tls "$domain"
    ensure_secret_access
}

# ensure_secret_access: on a Linux host, lets the group secrets_gid read the mounted key
# files. Elsewhere the file sharing of the engine does not apply host permissions.
ensure_secret_access() {
    local name changed=0
    [ "$(uname -s)" = Linux ] || return 0
    for name in authBuddy/secrets/auth-signing-key.pem secrets/tls/server.key secrets/tls/server.crt; do
        [ -f "$root/$name" ] || continue
        [ "$(stat -c '%g %a' "$root/$name")" = "$secrets_gid 640" ] && continue
        docker run --rm --network none --user 0 --cap-drop ALL --cap-add CHOWN --cap-add FOWNER \
            -v "$root/$name:/secret" --entrypoint sh "$helper_image" -c "chgrp $secrets_gid /secret && chmod 640 /secret" </dev/null \
            || die "Could not set the group of $name."
        changed=1
    done
    if [ "$changed" -eq 1 ]; then
        echo "+ secrets: key files made readable by the containers that mount them"
    else
        echo "= secrets: key file permissions are set"
    fi
}

# --- final summary --------------------------------------------------------------

is_windows() {
    case "$(uname -s)" in
        MINGW* | MSYS* | CYGWIN*) return 0 ;;
        *) return 1 ;;
    esac
}

# Git Bash on Windows has no tool that lists addresses reliably, so it asks .NET, as
# homebuddy.ps1 does.
IFS= read -r -d '' windows_addresses_script <<'HB_TEMPLATE' || true
foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
    if ($nic.OperationalStatus -ne 'Up') { continue }
    $properties = $nic.GetIPProperties()
    if (-not ($properties.GatewayAddresses | Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' -and $_.Address.ToString() -ne '0.0.0.0' })) { continue }
    foreach ($unicast in $properties.UnicastAddresses) {
        if ($unicast.Address.AddressFamily -eq 'InterNetwork') { $unicast.Address.ToString() }
    }
}
HB_TEMPLATE

# host_addresses: the private IPv4 addresses of the network interfaces that have a default
# gateway, which leaves out the virtual adapters of Docker, WSL, and virtual machines.
host_addresses() {
    if is_windows; then
        powershell.exe -NoProfile -NonInteractive -EncodedCommand \
            "$(printf '%s' "$windows_addresses_script" | iconv -f UTF-8 -t UTF-16LE | base64 -w 0)" 2>/dev/null
    elif command -v ip >/dev/null 2>&1; then
        ip -4 route show default | awk '{ for (i = 1; i < NF; i++) if ($i == "dev") print $(i + 1) }' | sort -u |
            while read -r device; do
                ip -4 -o addr show dev "$device" | awk '{ split($4, parts, "/"); print parts[1] }'
            done
    fi | tr -d '\r' | grep -E '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)' | LC_ALL=C sort -u
}

# print_addresses DOMAIN: the URLs of the user interfaces.
print_addresses() {
    local domain="$1"
    echo
    echo "Addresses:"
    printf '  %-14s https://%s.%s/\n' finanzBuddy "finanz" "$domain"
    printf '  %-14s https://%s.%s/\n' calendarBuddy "calendar" "$domain"
    printf '  %-14s https://%s.%s/\n' voiceBuddy "voice" "$domain"
    printf '  %-14s https://%s.%s/\n' authBuddy "auth" "$domain"
    printf '  %-14s https://%s.%s/\n' monitoring "monitoring" "$domain"
}

# print_summary: what the operator needs after `up` to open homeBuddy from other devices.
print_summary() {
    local domain addresses address
    domain="$(env_value "$env_file" HOMEBUDDY_DOMAIN homebuddy.home.arpa)"
    echo
    echo "homeBuddy is running."
    print_addresses "$domain"
    echo "  On this computer the same names under .localhost work without DNS entries."
    echo
    echo "CA certificate: secrets/tls/homebuddy-ca.crt"
    echo "  Install it on every device that opens homeBuddy (README.md, \"Trust the homeBuddy CA\")."
    echo
    echo "DNS entries for other devices (in the router, or in a computer's hosts file):"
    addresses="$(host_addresses)"
    if [ -z "$addresses" ]; then
        echo "  No private IPv4 address was found; put the address of this computer in front."
        addresses="<address>"
    fi
    while IFS= read -r address; do
        printf '  %s finanz.%s calendar.%s voice.%s auth.%s monitoring.%s\n' "$address" "$domain" "$domain" "$domain" "$domain" "$domain"
    done <<< "$addresses"
    if is_windows; then
        echo
        echo "Windows firewall: to let other devices connect, run once in PowerShell as administrator:"
        echo '  New-NetFirewallRule -DisplayName "homeBuddy" -Direction Inbound -Action Allow -Protocol TCP -LocalPort 80,443 -Profile Private -RemoteAddress LocalSubnet'
        echo "  The rule applies only while Windows treats your home network as Private."
        echo "Rancher Desktop: if other devices still cannot connect, see README.md, \"Open homeBuddy from other devices\"."
    fi
    echo
    echo "Never forward ports 80 or 443 on your router: homeBuddy is for the home network only."
}

# --- commands -------------------------------------------------------------------

# ensure_repositories: clones every missing service repository from repos.txt.
ensure_repositories() {
    bash "$root/scripts/repos.sh" clone || die "Cloning the service repositories failed; see the messages above."
}

init_stack() {
    require_docker
    ensure_repositories
    prepare_env
    prepare_secrets
    ensure_socket_gid
    ensure_networks
}

show_status() {
    require_docker
    local listing
    listing="$(docker compose -f "$compose_file" ps --all --format '{{.Name}} {{.State}} {{if .Health}}{{.Health}}{{else}}-{{end}}')" || die "Could not list the homeBuddy containers."
    if [ -z "$listing" ]; then
        echo "No homeBuddy containers exist."
    else
        local name state health
        while read -r name state health; do
            printf '%-34s %-12s %s\n' "$name" "$state" "$health"
        done <<< "$listing"
    fi

    print_addresses "$(env_value "$env_file" HOMEBUDDY_DOMAIN homebuddy.home.arpa)"
}

# One-shot services. `up --wait` fails for a container that exits, even with code 0, so they
# are not named in it; they still run as dependencies of the services that need them.
one_shot_services="homebuddy-volume-init"

# start_stack BUILD: init, then start every long-running service and wait until it is healthy.
# BUILD=1 also builds every application component from the service working trees.
start_stack() {
    local build="$1"
    init_stack
    local -a files=(-f "$compose_file")
    local -a mode=(--pull missing)
    if [ "$build" -eq 1 ]; then
        files+=(-f "$build_file")
        mode=(--build)
    fi
    local listing name
    listing="$(docker compose "${files[@]}" config --services)" \
        || die "Could not read the Compose configuration; see the messages above."
    local -a services=()
    while IFS= read -r name; do
        name="${name%$'\r'}"
        case " $one_shot_services " in
            *" $name "*) ;;
            *) services+=("$name") ;;
        esac
    done <<< "$listing"
    echo "> starting homeBuddy"
    docker compose "${files[@]}" up -d --wait --wait-timeout 600 --remove-orphans "${mode[@]}" "${services[@]}" \
        || die "Starting homeBuddy failed; see the messages above."
    print_summary
}

stop_stack() {
    require_docker
    docker compose -f "$compose_file" down || die "Stopping homeBuddy failed; see the messages above."
}

usage() {
    echo "Usage: homebuddy {init|up [--build]|down|status}" >&2
    exit 2
}

action="${1:-}"
if [ "$#" -gt 0 ]; then
    shift
fi

case "$action" in
    init)
        init_stack
        ;;
    status)
        show_status
        ;;
    down)
        stop_stack
        ;;
    up)
        if [ "$#" -eq 0 ]; then
            start_stack 0
        elif [ "$#" -eq 1 ] && [ "$1" = "--build" ]; then
            start_stack 1
        else
            usage
        fi
        ;;
    *)
        usage
        ;;
esac
