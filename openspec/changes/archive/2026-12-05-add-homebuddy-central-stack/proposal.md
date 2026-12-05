# Proposal

## Why

Starting homeBuddy today takes five hand-made `docker network create` calls, one `.env` per repository with hand-picked passwords, a hand-generated authBuddy signing key, and four `docker compose up` runs in the right order. A machine that never ran homeBuddy cannot start it without reading three READMEs, Traefik is defined three times (root, finanzBuddy, calendarBuddy) and only under a `production` profile that is never used, because homeBuddy runs only on a home PC. The containers themselves run with Docker's defaults: writable root filesystems, full default capabilities, root users in the UIs and in Alloy, Traefik and Alloy holding the raw Docker socket, every stack sharing one Compose `default` network per project, databases and brokers published on host ports, and outbound internet access from every container. homeBuddy holds a family's bank statements and calendar, and the user now wants it reachable from other devices in the home network, so the attack surface has to shrink before the entry point opens up.

## What Changes

- **One central stack.** The root `docker-compose.yml` becomes the single Compose project `homebuddy` that `include`s the Compose file of every service repository and adds the root services. One command starts, stops, and updates all of homeBuddy. Service compose files no longer define Traefik, host ports, or their own `default` network. **BREAKING**: service stacks are no longer started on their own; Compose service keys equal container names (`finanzbuddy-postgres`, `calendarbuddy-ui`, …) so the included files do not collide.
- **Idempotent bootstrap.** New equivalent scripts `scripts/homebuddy.sh` and `scripts/homebuddy.ps1` with `init`, `up`, `down`, and `status`. `up` starts homeBuddy on any machine: it clones missing service repositories, creates missing `.env` files with generated secrets (never changing an existing value), generates the authBuddy signing key and the local TLS certificate authority when missing, creates the shared internal networks, and runs `docker compose up -d --wait`.
- **Central Traefik, carefully configured.** One Traefik in the root stack, always running (no profile), the only container with host ports (80 and 443, bound to `HOMEBUDDY_BIND_ADDRESS`, default all interfaces for the home LAN). It uses a file provider instead of the Docker socket, serves HTTPS with a certificate from a locally generated, name-constrained homeBuddy CA, redirects HTTP to HTTPS, rejects clients outside private address ranges, enforces strict SNI, TLS 1.2+, request timeouts, body-size and rate limits, and sets security headers. It routes `finanz.<HOMEBUDDY_DOMAIN>`, `calendar.<HOMEBUDDY_DOMAIN>`, and `monitoring.<HOMEBUDDY_DOMAIN>` (and the same names under `.localhost`) to the two product UIs and Grafana. **BREAKING**: `TRAEFIK_DOMAIN`, `CALENDAR_DOMAIN`, `MONITORING_DOMAIN`, `TRAEFIK_ACME_EMAIL`, `GRAFANA_COOKIE_SECURE`, the `production` profile, and Let's Encrypt are removed; Grafana moves from `http://localhost:3001` to `https://monitoring.localhost`.
- **Network isolation tightened.** Every network except Traefik's ingress network is internal (no outbound internet). The shared `homebuddy` network is retired: Traefik reaches only the UIs and Grafana over `homebuddy-edge`; each product UI reaches authBuddy over its product's existing identity network. Each service's data tier (databases, Kafka, object storage) sits on a service-private internal network that its UI does not join.
- **Container hardening baseline.** Every container runs with `no-new-privileges`, all capabilities dropped (documented minimal exceptions), a non-root user, a read-only root filesystem with explicit writable mounts, memory and PID limits, pinned image versions, bounded logs, and a healthcheck where the image allows one. Only a read-only, allow-listed Docker socket proxy touches the Docker socket, and only Alloy can reach it. A CI check fails on any container that breaks the baseline.
- **Opt-in build mode.** `homebuddy up --build` builds every component from the working trees (root `docker-compose.build.yml`). It is not active by default; the auto-loaded root `docker-compose.override.yml` and the service override files are removed. No mode publishes a host port for an API, database, broker, object storage, or Prometheus; databases and the broker are reached with `docker exec`.
- Update `docs/ARCHITECTURE.md`, `README.md`, `AGENTS.md` (script parity rule covers the new scripts), `.gitignore`, `.env.example`, the Alloy configuration (component label from the container name, Docker API through the proxy), the Prometheus configuration (Traefik scrape job), and root CI (clone services, validate every Compose mode, run the hardening check, lint and smoke-test the bootstrap scripts).

## Capabilities

### New Capabilities

- `homebuddy-stack`: The single Compose project, how service compose files are included, the bootstrap scripts and their idempotency guarantees (fresh machine, repeated runs), secret generation, and the build mode.
- `homebuddy-edge`: The central Traefik as the only entry point: host ports and bind address, hostnames, local CA and TLS policy, LAN-only access, HTTP hardening (headers, limits, timeouts, forwarded headers), routing to UIs and Grafana, and what is never routed.
- `homebuddy-container-hardening`: The security baseline every homeBuddy container meets, the allowed exceptions, the Docker socket rule, secret handling, and its automated check.

### Modified Capabilities

- `homebuddy-deployment`: The network topology (no shared `homebuddy` network, `homebuddy-edge`, UIs on their identity network, service-private internal networks, no outbound access, shared networks created by the bootstrap), the replacement of "One shared Traefik serves all product domains" by `homebuddy-edge`, Compose service keys equal to container names, and host ports reduced to Traefik's, in every mode.
- `homebuddy-monitoring`: Grafana reached through Traefik at `monitoring.<HOMEBUDDY_DOMAIN>`, Prometheus not published at all, metrics networks created by the bootstrap, no `production` profile, and a Traefik scrape target over its own internal network.
- `homebuddy-logging`: The collector reads the Docker API only through the socket proxy, the `component` label comes from the container name, and the stack starts with the central stack instead of "with and without the production profile".
- `homebuddy-tracing`: The trace stack starts with the central stack (no `production` profile wording); the isolation rules are unchanged.
- `homebuddy-delivery`: Released images are deployed by setting the version in the service's `.env` and running `homebuddy up`; building from source moves from per-service override files to `homebuddy up --build`; root CI clones the service repositories, validates the default and build Compose configurations, runs the hardening check, and checks the bootstrap scripts.

## Coordinated per-service changes

| Order | Repository | Change | Delivers |
|---|---|---|---|
| 1 | authBuddy | [`adopt-auth-central-stack`](../../../authBuddy/openspec/changes/archive/2026-12-05-adopt-auth-central-stack/proposal.md) | Service keys equal container names, private internal network, identity networks without the `homebuddy` network, hardened `auth-service` and PostgreSQL, override file removed, client IP taken from the trusted proxy chain for rate limiting |
| 1 | finanzBuddy | [`adopt-finanz-central-stack`](../../../finanzBuddy/openspec/changes/archive/2026-12-05-adopt-finanz-central-stack/proposal.md) | Own Traefik removed, service keys renamed, data tier on a private internal network, UI on unprivileged nginx (port 8080) joining `finanzbuddy-identity` and `homebuddy-edge`, hardened PostgreSQL, Kafka (with a data volume), SeaweedFS, exporter, and Spring components, pinned base images, override file removed |
| 1 | calendarBuddy | [`adopt-calendar-central-stack`](../../../calendarBuddy/openspec/changes/archive/2026-12-05-adopt-calendar-central-stack/proposal.md) | Own Traefik removed, service keys renamed, private internal network, UI on unprivileged nginx (port 8080) joining `calendarbuddy-identity` and `homebuddy-edge`, hardened PostgreSQL and `calendar-api`, pinned base images, override file removed |
| 2 | root | this change | Central compose with `include`, Traefik edge, bootstrap scripts, socket proxy, hardened root services, build mode, CI, documentation |

Rollout order: the three step-1 changes are implemented on their branches in any order, but merged together with step 2, because the new root file includes their compose files (the old files collide on keys such as `postgres` and `ui`) and the new service files no longer start on their own. authBuddy is listed first only because the product APIs need its JWKS at runtime; within the single stack, `depends_on` and healthchecks enforce that order. A machine moves to the new layout with one `scripts/homebuddy.sh up` (or `.ps1`).

## Non-goals

- Exposure to the internet, public DNS, and Let's Encrypt certificates. A later change can add an ACME mode to `homebuddy-edge`.
- Single sign-on or an authentication gateway in front of the UIs; the products and Grafana keep their own sign-in.
- Content Security Policy design for the product UIs beyond what each per-service change decides; Traefik sets only headers that are safe for every UI.
- Changing the Windows firewall or Rancher Desktop settings from the scripts; they print the required steps instead.
- Image vulnerability scanning, signing verification at deploy time, rootless Docker, and seccomp or AppArmor profiles beyond Docker's defaults.
- `assistantBuddy`, which is not yet in `repos.txt`; a new service joins the central stack through its own umbrella change following these capabilities.

## Impact

- Root: `docker-compose.yml` (rewritten), new `docker-compose.build.yml`, removed `docker-compose.override.yml`, new `traefik/` (static and dynamic configuration), `monitoring/alloy/config.alloy`, `monitoring/prometheus/prometheus.yml`, Grafana environment, new `scripts/homebuddy.sh` and `scripts/homebuddy.ps1` with tests, a CI hardening check, `.github/workflows/ci.yml`, `.env.example`, `.gitignore` (`/secrets/`), `README.md`, `AGENTS.md`, `docs/ARCHITECTURE.md`, and specs `homebuddy-stack`, `homebuddy-edge`, `homebuddy-container-hardening`, `homebuddy-deployment`, `homebuddy-monitoring`, `homebuddy-logging`, `homebuddy-tracing`, `homebuddy-delivery`.
- authBuddy, finanzBuddy, calendarBuddy: `docker-compose.yml`, removed `docker-compose.override.yml`, UI `Dockerfile` and `nginx.conf` (product services), `.env.example`, CI compose validation, READMEs and architecture docs, per-service specs.
- Operators (the user's PC): new variables `HOMEBUDDY_DOMAIN` and `HOMEBUDDY_BIND_ADDRESS`; the homeBuddy CA certificate must be trusted on every device that opens homeBuddy; LAN devices need DNS entries (router or hosts file) for the three hostnames; Windows firewall and Rancher Desktop must allow inbound 80/443 for LAN access.
