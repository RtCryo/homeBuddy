#!/usr/bin/env bash
# Check every homeBuddy container against the hardening baseline of the root capability
# homebuddy-container-hardening, on the resolved Compose configuration of the default and
# build modes. Exceptions come from security/hardening-exceptions.json (container -> rule ->
# reason). An exception for a container that no longer exists is an error too.
#
# Usage: scripts/ci/check-hardening.sh
#
# It runs in CI (Linux, needs docker compose and jq) after the .env files exist, so it has no
# PowerShell twin. Exit code 0: every rule holds; 1: violations; 2: the check could not run.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
exceptions="$root/security/hardening-exceptions.json"

for tool in docker jq; do
    command -v "$tool" >/dev/null 2>&1 || { echo "! hardening: $tool is required" >&2; exit 2; }
done

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

render() {
    local mode="$1"
    shift
    docker compose "$@" config --format json > "$work/$mode.json" \
        || { echo "! hardening: docker compose config failed for the $mode mode" >&2; exit 2; }
}
render default -f "$root/docker-compose.yml"
render build -f "$root/docker-compose.yml" -f "$root/docker-compose.build.yml"

# shellcheck disable=SC2016  # the $ signs below belong to jq
program='
# Networks that the bootstrap creates as internal networks (scripts/homebuddy.sh).
def bootstrap_networks:
  ["homebuddy-edge", "finanzbuddy-identity", "calendarbuddy-identity",
   "authbuddy-metrics", "finanzbuddy-metrics", "calendarbuddy-metrics",
   "voicebuddy-identity", "voicebuddy-metrics", "voicebuddy-embed", "calendarbuddy-voice",
   "authbuddy-identity"];

# The only container that may mount each private key.
def key_owners:
  {"tls_server_key": "homebuddy-traefik", "auth_signing_key": "authbuddy-auth-service"};

def violation($rule; $detail): {rule: $rule, detail: $detail};

def image_tag:
  split("@")[0] | split("/")[-1] | if contains(":") then split(":")[-1] else "" end;

def service_violations($name; $service; $oneshot):
  $service |
  (select((.security_opt // []) | any(. == "no-new-privileges:true" or . == "no-new-privileges") | not)
    | violation("no-new-privileges"; "security_opt lacks no-new-privileges:true")),
  (select((.cap_drop // []) | any(ascii_upcase == "ALL") | not)
    | violation("cap-drop-all"; "cap_drop lacks ALL")),
  ((.cap_add // [])[] | violation("cap-add:\(.)"; "adds the capability \(.)")),
  (select((.user // "") | split(":")[0] | . == null or . == "0" or . == "root")
    | violation("non-root-user"; "user is \(.user // "not set")")),
  (select(.read_only != true)
    | violation("read-only-rootfs"; "read_only is not true")),
  ((.tmpfs // [])[] | select((split(":")[1] // "") | split(",") | any(. == "exec" or . == "suid"))
    | violation("tmpfs-flags"; "tmpfs \(.) allows exec or suid")),
  (select((.mem_limit // .deploy.resources.limits.memory // "0") | tostring == "0")
    | violation("memory-limit"; "no memory limit")),
  (select((.pids_limit // .deploy.resources.limits.pids // 0) | tonumber <= 0)
    | violation("pids-limit"; "no process limit")),
  (select(.privileged == true) | violation("privileged"; "runs privileged")),
  (select([.network_mode, .pid, .ipc, .userns_mode] | any(. == "host"))
    | violation("host-namespace"; "uses a host namespace")),
  (select((.devices // []) | length > 0) | violation("devices"; "adds host devices")),
  ((.volumes // [])[] | select(.type == "bind")
    | if (.source | endswith("docker.sock")) then
        select($name != "homebuddy-docker-socket-proxy" or .read_only != true)
        | violation("docker-socket"; "only the socket proxy may mount the Docker socket, read-only")
      else
        select(.read_only != true or (.source | startswith($root + "/") | not))
        | violation("bind-mount"; "\(.source) must be a read-only path inside the workspace")
      end),
  # Images built from source are tagged <service>-<component>:dev by the build mode.
  (select(.build == null) | (.image // "") | select(image_tag | . == "latest" or (test("[0-9]") | not))
    | violation("image-version"; "\(.) is not pinned to a version")),
  (select(.logging.driver != "json-file" or .logging.options["max-size"] != "10m"
          or .logging.options["max-file"] != "3")
    | violation("log-rotation"; "logs are not json-file with max-size 10m and max-file 3")),
  (select(.healthcheck == null or .healthcheck.disable == true or .healthcheck.test == ["NONE"])
    | violation("healthcheck"; "no healthcheck")),
  (if $oneshot then
     select((.restart // "no") != "no") | violation("restart"; "a one-shot must not restart")
   else
     select(.restart != "unless-stopped") | violation("restart"; "restart is not unless-stopped")
   end),
  (select($name != "homebuddy-traefik" and ((.ports // []) | length > 0))
    | violation("ports"; "only Traefik may publish ports")),
  (select((.networks // {}) | has("default"))
    | violation("default-network"; "joins the implicit default network")),
  ((.secrets // [])[].source | select(test("key"))
    | select(key_owners[.] != $name)
    | violation("private-key-scope"; "mounts the private key \(.)"));

def members($config; $network):
  [$config.services | to_entries[] | select((.value.networks // {}) | has($network)) | .key] | sort;

def network_violations($config):
  ($config.networks // {} | to_entries[]
    | .key as $key | .value as $network
    | if $key == "homebuddy-ingress" then
        select(members($config; $key) != ["homebuddy-traefik"])
        | {subject: $key, rule: "ingress-members", detail: "only Traefik may join the ingress network"}
      # The way of voiceBuddy to the speech provider: not internal, and only the relay may join it.
      # The same for calendarBuddy and Google. Each relay network has its own relay as only member.
      elif $key == "voicebuddy-egress" or $key == "calendarbuddy-egress" then
        select(members($config; $key) != [$key])
        | {subject: $key, rule: "egress-members", detail: "only the relay may join the egress network"}
      elif $network.external == true then
        select(bootstrap_networks | index($network.name) == null)
        | {subject: $key, rule: "network-internal", detail: "external network that the bootstrap does not create as internal"}
      else
        select($network.internal != true)
        | {subject: $key, rule: "network-internal", detail: "network is not internal"}
      end),
  (select(members($config; "homebuddy-docker-api") != ["homebuddy-alloy", "homebuddy-docker-socket-proxy"])
    | {subject: "homebuddy-docker-api", rule: "docker-api-members", detail: "only Alloy and the socket proxy may join"});

def mode_violations($mode):
  . as $config
  | ([$config.services[] | (.depends_on // {}) | to_entries[]
      | select(.value.condition == "service_completed_successfully") | .key]) as $oneshots
  | (
      ($config.services | to_entries[] | .key as $name | .value as $service
        | service_violations($name; $service; $oneshots | index($name) != null)
        | select($exceptions[0][$name][.rule] == null)
        | {subject: $name, rule, detail}),
      network_violations($config)
    )
  | . + {mode: $mode};

[ ($default[0] | mode_violations("default")), ($build[0] | mode_violations("build")) ] as $found
| ([$default[0].services, $build[0].services] | add | keys) as $containers
| [ $exceptions[0] | keys[] | select(. as $name | $containers | index($name) == null)
    | {subject: ., rule: "stale-exception", detail: "listed in the exceptions file but not in any Compose file", modes: []} ]
  + [ $found | group_by([.subject, .rule, .detail])[]
      | {subject: .[0].subject, rule: .[0].rule, detail: .[0].detail, modes: (map(.mode) | unique)} ]
| .[]
| "! hardening: \(.subject): \(.rule): \(.detail)\(if .modes == [] then "" else " (\(.modes | join(", ")))" end)"
'

report="$(jq -n -r \
    --arg root "$root" \
    --slurpfile default "$work/default.json" \
    --slurpfile build "$work/build.json" \
    --slurpfile exceptions "$exceptions" \
    "$program")" || { echo "! hardening: the check itself failed" >&2; exit 2; }

if [ -n "$report" ]; then
    printf '%s\n' "$report" >&2
    exit 1
fi
echo "= hardening: $(jq '.services | length' "$work/default.json") containers pass in the default and build modes"
