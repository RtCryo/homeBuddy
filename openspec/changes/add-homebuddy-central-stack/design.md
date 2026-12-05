# Design

## Context

See proposal.md for the motivation. Current state that shapes the approach:

- Four Compose projects (`homebuddy`, `authbuddy`, `finanzbuddy`, `calendarbuddy`) share five hand-created external networks (`homebuddy`, two `<service>-identity`, three `<service>-metrics`). Each service stack puts all its containers on its own Compose `default` network, so a UI can reach its database.
- Three Traefik definitions (root, finanzBuddy, calendarBuddy), all under `profiles: [production]` and all mounting `/var/run/docker.sock`. Alloy mounts the socket too and runs as root.
- Duplicate Compose keys across repositories: `postgres` (3×), `ui` (2×). Alloy's `component` label is the Compose service key.
- Earlier per-service stacks named their volumes after the old projects. The bootstrap does no migration, and this machine has none of those volumes. finanzBuddy's Kafka has no volume.
- The only host is the user's Windows 10 PC with Rancher Desktop (dockerd), Compose v5.7. There is no production server. Host port 8090 is taken by an unrelated program.
- UIs are `nginx:alpine` running as root on port 80; Spring components already run as user `app`.

## Goals / Non-Goals

**Goals:**
- `scripts/homebuddy.(sh|ps1) up` is the only command an operator needs, on a fresh machine and on this one.
- The default runtime has exactly one listening host surface (Traefik 443, plus 80 for redirects) and no container with outbound internet access except Traefik.
- The hardening baseline is enforced by CI, not by review.

**Non-Goals:**
- Making each service repository runnable on its own. Service-level development uses `homebuddy up --build`, and service tests use Testcontainers as before.
- Kubernetes, Swarm, or Docker secrets in Swarm mode.
- A debug mode, or host access to databases, Kafka, object storage, or APIs for running a service outside Docker. Everything runs in Docker.

## Decisions

### 1. Compose `include` with service keys equal to container names

The root `docker-compose.yml` uses `include:` with one entry per service repository (`path: <Service>/docker-compose.yml`, `project_directory: <Service>`, `env_file: <Service>/.env`), followed by the root services. Each included file keeps its own relative paths (`./secrets/auth-signing-key.pem`) and `.env` interpolation, so ownership of each service's container definitions stays in its repository.

All service keys are renamed to their container names (`authbuddy-postgres`, `authbuddy-auth-service`, `finanzbuddy-api-gateway`, `calendarbuddy-ui`, …). Within a service, existing DNS names keep working through network aliases on the service's own backend network (for example alias `postgres` on `finanzbuddy-backend`). Aliases are scoped to one network, so `postgres` on `finanzbuddy-backend` and on `calendarbuddy-backend` do not collide.

Alternatives considered:
- *Several `-f` files:* relative paths resolve against the first file's directory, which breaks build contexts and secret paths of the service files.
- *Root defines every container:* moves service-owned definitions (images, environment, healthchecks) into the root repository, which contradicts the repository boundaries in `AGENTS.md`.

### 2. Shared networks are external and created by the bootstrap

Networks used by more than one Compose file (`homebuddy-edge`, `finanzbuddy-identity`, `calendarbuddy-identity`, `authbuddy-metrics`, `finanzbuddy-metrics`, `calendarbuddy-metrics`) are declared `external: true` in every file that uses them and are created by `init` with `docker network create --internal --label org.homebuddy.managed=true`. Networks used by only one file are defined there with `internal: true`: `<service>-backend` in each service file, and `homebuddy-ingress` (not internal), `homebuddy-backend`, `homebuddy-docker-api`, and `homebuddy-traefik-metrics` in the root file.

Why external: networks created by Compose carry a project label, and Compose refuses an existing network with a different or missing label. This machine already has hand-made networks with these names, so Compose-managed definitions would fail exactly in the "already ran before" case. External networks also avoid depending on whether `include` accepts the same network definition from two files. If `include` rejects identical external declarations, each file uses a file-specific key with the shared `name:` (for example key `auth-finanzbuddy-identity` with `name: finanzbuddy-identity` in authBuddy). Task 1.1 settles this.

Resulting topology:

| Network | Internal | Members |
|---|---|---|
| `homebuddy-ingress` | no | traefik |
| `homebuddy-edge` | yes | traefik, finanzbuddy-ui, calendarbuddy-ui, grafana |
| `finanzbuddy-identity` | yes | finanzbuddy-api-gateway, finanzbuddy-ui, authbuddy-auth-service (alias `auth`) |
| `calendarbuddy-identity` | yes | calendarbuddy-calendar-api, calendarbuddy-ui, authbuddy-auth-service (alias `auth`) |
| `<service>-metrics` | yes | prometheus, alloy, that service's application components and exporters |
| `authbuddy-backend` | yes | authbuddy-auth-service, authbuddy-postgres |
| `finanzbuddy-backend` | yes | api-gateway, parser-service, postgres, kafka, kafka-exporter, minio (all `finanzbuddy-`) |
| `calendarbuddy-backend` | yes | calendarbuddy-calendar-api, calendarbuddy-postgres |
| `homebuddy-backend` | yes | prometheus, grafana, loki, tempo, alloy |
| `homebuddy-docker-api` | yes | docker-socket-proxy, alloy |
| `homebuddy-traefik-metrics` | yes | traefik, prometheus |

`homebuddy-traefik-metrics` is the one exception to "Traefik reaches only the UIs and Grafana": Prometheus must connect to Traefik to scrape it, and a Docker network is open in both directions, so Traefik can also query Prometheus on `:9090` (verified in task 6.4). Prometheus runs without `--web.enable-admin-api` and `--web.enable-lifecycle`, so such a query can read metrics but cannot change or delete data. Alternatives rejected: pushing Traefik metrics over OTLP only moves the shared network to Alloy and drops the scrape target; basic authentication on Prometheus adds a secret to Grafana and every scrape without removing the connection.

The identity networks have fixed subnets (`finanzbuddy-identity` `172.16.101.0/24`, `calendarbuddy-identity` `172.16.102.0/24`). authBuddy trusts `X-Forwarded-For` only from `172.16.0.0/12` (decision 9), and Docker picks `192.168.x.x` once its `172.x` pools are used up, which had already happened to other networks on this PC. `172.16.0.0/16` is not part of Docker's default pools, so automatic allocation cannot take these ranges first; a hand-made network that does makes `init` fail with instructions. The other shared networks keep engine-chosen subnets.

The UI reaches its API by container name over the identity network, so the nginx upstreams change from `api-gateway`/`calendar-api` to `finanzbuddy-api-gateway`/`calendarbuddy-calendar-api` in the per-service changes.

### 3. Traefik: file provider, unprivileged, no socket

The root stack owns routing, so Traefik needs no service discovery. It uses a static configuration file `traefik/traefik.yml` and a dynamic directory `traefik/dynamic/` (file provider with Go templates, `{{ env "HOMEBUDDY_DOMAIN" }}`), mounted read-only. Dropping the Docker provider removes the most dangerous mount from the only container that faces the network.

- **Entry points:** `web` on `:8080` (redirect to `https` on port `:443`, explicitly, because the internal entry point port differs), `websecure` on `:8443`, and `internal` on `:8082` for `ping` and `metrics`. Traefik runs as UID 65532 without capabilities; Compose maps `${HOMEBUDDY_BIND_ADDRESS:-0.0.0.0}:80→8080` and `:443→8443`. `internal` is reachable only on `homebuddy-traefik-metrics`, because Traefik listens on all its interfaces but only Prometheus shares that network, and 8082 is never published.
- **Hardening:** `api.dashboard=false`, `global.checkNewVersion=false`, `global.sendAnonymousUsage=false`, `forwardedHeaders.insecure=false` with no trusted IPs on both entry points, `respondingTimeouts` (read 60s, write 60s, idle 180s), log level `WARN`, JSON access log on stdout with `fields.headers.defaultMode: drop`.
- **TLS (`dynamic/tls.yml`):** default certificate from `/run/secrets/tls-server.crt|key` (Compose file secrets), `tls.options.default` with `minVersion: VersionTLS12`, TLS 1.2 ECDHE-AEAD suites only, `curvePreferences` X25519/P-256, and `sniStrict: true`.
- **Middlewares (`dynamic/middlewares.yml`):** `lan-only` (`ipAllowList` with 127.0.0.0/8, 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 169.254.0.0/16, ::1/128, fc00::/7, fe80::/10), `secure-headers`, `rate-limit` (per source IP: average 100/s, burst 200), `auth-rate-limit` (average 1/s, burst 10, period 1s), `in-flight` (50 per IP), `body-1m`/`body-16m` (`buffering.maxRequestBodyBytes`). Chains: `edge-default` = lan-only → secure-headers → rate-limit → in-flight → body-1m; finanzBuddy uses body-16m. The `buffering` middleware also buffers responses, and it writes every request or response over 1 MiB to a temporary file. Traefik therefore gets a `tmpfs` on `/tmp`, capped at 64 MiB (room for several parallel maximum-size uploads inside the memory limit); without it, uploads and large Grafana assets fail with 500 on the read-only root file system.
- **Routers (`dynamic/routers.yml`):** `finanzbuddy`, `calendarbuddy`, `grafana` on `websecure`, each `Host(<name>.{{domain}}) || Host(<name>.localhost)`, plus `finanzbuddy-auth` and `calendarbuddy-auth` with the same hosts and `PathPrefix(/api/auth/)` and the auth rate limit (priority higher than the host router). A router on `web` matching every host applies lan-only and the redirect. Services: `http://finanzbuddy-ui:8080`, `http://calendarbuddy-ui:8080`, `http://homebuddy-grafana:3000`.

Alternative considered: Docker provider through the socket proxy. It keeps routing labels in service files, but gives the internet-facing container a Docker API path, and every UI would still need root-agreed labels.

### 4. Local, name-constrained CA generated in a helper container

`init` creates under `secrets/tls/` (Git-ignored, directory mode 0700 where supported):
- `ca.key` (EC P-256), `ca.crt` (10 years, `basicConstraints=critical,CA:TRUE,pathlen:0`, `nameConstraints=critical,permitted;DNS:<HOMEBUDDY_DOMAIN>,permitted;DNS:localhost`; per RFC 5280 a DNS constraint also covers subdomains);
- `server.key` (EC P-256) and `server.crt` (397 days, SANs exactly `finanz|calendar|monitoring` × `<domain>|localhost`, `extendedKeyUsage=serverAuth`);
- `homebuddy-ca.crt`, a copy of `ca.crt` with an operator-friendly name, to install on devices.

Renewal: the server certificate is renewed when it expires within 30 days or its SAN set differs. The CA is replaced only when the domain is outside its constraints. `ca.key` is never mounted into a container.

Key access on Linux: Compose mounts a file secret as a bind mount, so the container sees the host's owner and mode, and a non-root user cannot read a mode-0600 file of the host user. `init` therefore sets the group `52000` and mode `0640` on `authBuddy/secrets/auth-signing-key.pem`, `server.key`, and `server.crt`, through a one-off helper that has only the `CHOWN` and `FOWNER` capabilities, and Traefik and auth-service join that group with `group_add`. A fixed, dedicated group keeps the files closed to the host user's own group. On Windows and macOS the engine's file sharing does not apply host permissions, so the scripts skip the step. `scripts/ci/check-secret-access.sh` checks every mounted secret on the CI runner.

All OpenSSL work runs in a pinned helper image with `--network none` and **no bind mounts**: inputs (CA key and certificate when signing) go in over stdin, and the PEM outputs come back on stdout, framed by marker lines that the script splits into files. This avoids Windows path translation in `docker run -v` and the byte-mangling of binary output in Windows PowerShell 5.1, because every artifact is text. Random secrets come from the same helper (`openssl rand -hex 32`), so both scripts produce the same format.

### 5. Bootstrap scripts

`scripts/homebuddy.sh` and `scripts/homebuddy.ps1` follow the parity rule for `repos.sh`/`repos.ps1` (same commands, messages, exit codes; changed in the same commit). `init` steps, each idempotent, in order (any failure stops before containers start):

1. Check `docker info` and `docker compose version` (≥ 2.20).
2. Clone missing repositories through `scripts/repos.(sh|ps1) clone`.
3. `.env` files: root and every service. Secret keys are marked in `.env.example` by the value `@generate` (for example `DB_PASSWORD=@generate`). A missing `.env` is copied with each `@generate` replaced. For an existing `.env`, missing keys are appended (generated if marked). Existing lines are never rewritten. Known weak values (`change-me`, `minioadmin`, `finanzbuddy`, `replace-with-a-strong-internal-api-key`) in secret keys produce a warning. Files are written as UTF-8 without BOM with LF endings in both shells.
4. Secrets: `authBuddy/secrets/auth-signing-key.pem` (RSA 3072, PKCS#8) and the TLS files from decision 4.
5. Host facts: `DOCKER_SOCKET_GID` (group of `/var/run/docker.sock` as seen by the engine, read through a one-off helper) is appended to the root `.env` if missing.
6. Shared networks (decision 2): create them if missing; re-create one that is not internal, or an identity network without its fixed subnet, when it has no endpoints, and fail with instructions otherwise.

`up [--build]` runs `init`, then `docker compose -f docker-compose.yml [-f docker-compose.build.yml] up -d --wait --wait-timeout 600 --remove-orphans <long-running services>` (`--pull missing`, or `--build` in build mode). `<long-running services>` is `docker compose config --services` without the one-shot services that the scripts list by name (for example `homebuddy-volume-init`): Compose 5.7 fails `--wait` for a one-shot that exits 0 (spike 1.1), then prints the UI URLs, the CA file path, the host's private IPv4 addresses with the hosts-file or router DNS lines to add, and, on Windows, the firewall command to run as administrator. `down` runs `docker compose … down` without `-v`. `status` runs `docker compose ps` in a fixed format, plus URLs.

Alternative considered: an init container inside Compose that generates secrets into a volume. It would need every service to read `*_FILE` secrets (SeaweedFS and the Spring components do not today) and still could not create external networks.

### 6. No migration from earlier versions

The bootstrap does not migrate data from the earlier per-service stacks. It does not detect, stop, or remove their containers, networks, or volumes, and this PC has no such volumes. An operator who still runs an earlier per-service stack stops it by hand before the first `up`. The new stack creates its own volumes through Compose.

### 7. Docker socket proxy

`homebuddy-docker-socket-proxy` uses `wollomatic/socket-proxy` (distroless, non-root, allowlist by method and regex path, `-allowfrom` by host name). It is configured to allow only `GET` on `^(/_ping|/v[0-9.]+/(containers/json|containers/[a-zA-Z0-9_.-]+/(json|logs)|events|version|_ping|networks))$` and `HEAD` on `^/_ping$`, it listens on `:2375` on `homebuddy-docker-api` only, and it runs as UID 65534 with `group_add: ${DOCKER_SOCKET_GID}` and the socket mounted read-only. Alloy uses `host = "tcp://homebuddy-docker-socket-proxy:2375"` for `discovery.docker` and `loki.source.docker`.

Task 3.3 confirmed the list against Alloy's real requests. The Docker client pings without an API version to negotiate one, and `discovery.docker` always reads the network list to label its targets: without `/networks` it discovers nothing and no log is collected. The list returns network names, labels, and address settings; `GET /networks/{id}`, which also lists a network's containers, stays rejected.

Alternative considered: `tecnativa/docker-socket-proxy`. Its HAProxy-based switches are per API section (`CONTAINERS=1` also allows other GETs under `/containers`, which is acceptable) but it runs as root and needs a writable file system.

### 8. Hardening baseline per container

Common Compose extension fields in every file (`x-hardening`, `x-logging`) carry `security_opt: [no-new-privileges:true]`, `cap_drop: [ALL]`, `read_only: true`, `restart: unless-stopped`, and the log rotation. Each service sets `user`, `tmpfs`, `mem_limit`, and `pids_limit`. Starting values, tuned during verification:

| Container | User | Writable | mem / pids | Caps / notes |
|---|---|---|---|---|
| traefik | 65532 | tmpfs `/tmp` (64 MiB) | 256m / 256 | none |
| docker-socket-proxy | 65534 + socket gid | none | 64m / 64 | none |
| prometheus | 65534 | `prometheus-data` | 1g / 256 | none |
| grafana | 472 | `grafana-data`, tmpfs `/tmp` | 512m / 256 | none |
| loki | 10001 | `loki-data`, tmpfs `/tmp` | 1g / 256 | none |
| tempo | 10001 | `tempo-data` | 1g / 256 | no healthcheck (distroless) |
| alloy | 473 | `alloy-data`, tmpfs `/tmp` | 512m / 256 | none |
| volume-init (one-shot, replaces `tempo-init`) | root | the volumes it hands over | 32m / 32 | `CHOWN`, `FOWNER`, `DAC_OVERRIDE`; no healthcheck |
| `*-postgres` | 70:70 | data volume, tmpfs `/var/run/postgresql`, `/tmp` | 512m / 256 | none (per-service init hands over the volume if needed) |
| Spring components | `app` | tmpfs `/tmp` | 768m / 512 | none |
| UIs (`nginx-unprivileged`, port 8080) | 101 | tmpfs `/tmp` | 64m / 64 | none |
| finanzbuddy-kafka | 1000 | new `kafka-data` volume, tmpfs `/tmp`, `/opt/kafka/config`, `/opt/kafka/logs` (the last two owned by 1000) | 1g / 512 | the image writes its configuration at start |
| finanzbuddy-minio (SeaweedFS) | 1000:1000 | `minio-data`, tmpfs `/tmp` | 512m / 256 | none: the image runs as its own user without its root entry step |

Exceptions live in `security/hardening-exceptions.json` (container → rule → reason). The check `scripts/ci/check-hardening.sh` reads `docker compose … config --format json` for each mode with `jq`. It runs only in CI and on Linux, so it has no PowerShell twin.

No mode publishes a port of any container other than Traefik, so there is no debug Compose file and no debug network. A developer reaches a database or the broker with `docker exec` into its container.

### 9. Client address and Grafana settings

Traefik sets `X-Forwarded-For` and `X-Real-IP` from the connection. UIs use nginx `real_ip_header X-Forwarded-For` with `set_real_ip_from` for the private ranges, because only Traefik and homeBuddy containers can connect to a UI. authBuddy reads the header through Tomcat (`server.forward-headers-strategy=native`) and trusts it only from loopback and `172.16.0.0/12`, narrower than Tomcat's default so that a home-network client is never taken for a proxy; its per-IP rate limit therefore counts the address that the edge received, which the fixed subnets of the identity networks guarantee (decision 2). The product APIs do not evaluate forwarded headers and do not use client addresses. Grafana gets `GF_SERVER_ROOT_URL=https://monitoring.${HOMEBUDDY_DOMAIN}/`, `GF_SECURITY_COOKIE_SECURE=true`, `GF_SECURITY_COOKIE_SAMESITE=strict`, `GF_SECURITY_DISABLE_GRAVATAR=true`, `GF_ANALYTICS_REPORTING_ENABLED=false`, `GF_ANALYTICS_CHECK_FOR_UPDATES=false`, and `GF_ANALYTICS_CHECK_FOR_PLUGIN_UPDATES=false`, because it has no outbound access anyway.

### Spike results (task 1.1, Compose v5.7.0, Docker Engine 29.9.2, Rancher Desktop)

Throwaway project in the scratchpad, nothing committed. Every result below was produced by the commands named.

- **`include` with the same external network in two files** (`name: spike-shared`, `external: true` in both): `docker compose config` and `up` accept it, and both containers join the network. Decision 2 therefore keeps identical external declarations; no file-specific keys are needed.
- **`env_file` and `project_directory` per include:** each included file interpolates from its own `.env`; `TOKEN_A` from `a/.env` reached its container. Relative paths (`./secrets/...`) resolve against the included file's folder.
- **The same alias `postgres` on two internal networks in two files:** `docker compose config` accepts it; aliases are scoped to one network, so they do not collide.
- **A one-shot container** (`restart: "no"`, exit 0) in the project:
  - `up -d --wait` over the whole project exits 1 with `container spike-a-init exited (0)`.
  - `up -d --wait pub a-api b-db` (the long-running service keys only) exits 0 with every container healthy; `up -d a-init` then runs the one-shot separately, exit 0.
  - Decision 5 is changed accordingly, and the `--wait` risk is settled.
- **A container attached only to internal networks** that declares `ports: ["127.0.0.1:18081:8080"]`: `docker port` lists no mapping and the host gets no answer on 127.0.0.1:18081. A published port therefore needs a non-internal network, which no mode of homeBuddy uses.
- **Address pools (blocking, not covered by the design):** this workstation has 41 Docker networks, and Docker's default address pools are exhausted. `docker network create --internal <name>` fails with `all predefined address pools have been fully subnetted`. A Compose-managed (non-external) network in an included file fails the same way: `failed to create network homebuddy_a-backend: ... all predefined address pools have been fully subnetted`. A network created with an explicit `--subnet` succeeds. Compose-managed networks could therefore not be tested in the pool-free spike, and the central stack cannot start here until the pool is freed or enlarged. See Risks.

### Helper image (task 2.1, resolves the first open question)

`alpine/openssl:3.5.10`, pinned by digest `sha256:397a274428e17bcddd5c4b3a9d8d7ae8c37fe478ccba90456c4e2354153f86b0`. Verified in the image with `--network none`: OpenSSL 3.5.10, `openssl rand -hex 32` returns 64 characters, `stat` exists.

### Runtime verification (task 6.2)

Checked on the running stack in build mode (Rancher Desktop, 12 CPUs, 8 GB VM):

- `docker inspect`: every running container has a non-root user, a read-only root file system, `no-new-privileges`, all capabilities dropped and none added, memory and process limits, and restart `unless-stopped`. The exited one-shot `homebuddy-volume-init` is the only root container (`CHOWN`, `FOWNER`, `DAC_OVERRIDE`, no network).
- Where a shell exists, `CapEff` is 0 and writing to `/`, `/app`, and `/usr` fails.
- Only Traefik reaches `https://example.com`. The distroless containers (Loki, Tempo, socket proxy) were tested from a container sharing their network namespace.
- Sign-up through finanzBuddy, sign-in through calendarBuddy, statement uploads of 1.5 and 9.5 MiB with parsing and download, and creating and editing an appointment all work through the edge. A 20 MiB body on finanzBuddy and a 2 MiB body on calendarBuddy get 413.
- Peaks under that load stayed below 80% of both limits, with no OOM kill and no restart, so the limits above stay. Highest: Grafana (memory 74%, processes 72%, without dashboard load), parser service (memory 67%), Kafka (memory 65%).

## Risks / Trade-offs

- [Rancher Desktop on Windows may forward published ports only to the Windows loopback interface, and Windows Firewall blocks inbound 80/443 by default] → Document and print the required Rancher Desktop setting and the `New-NetFirewallRule` command (Private profile only); verify from a phone in task 6.4. The scripts never change firewall or Rancher settings.
- [Rancher Desktop hides client addresses: Traefik receives every client with an internal address of the engine (`192.168.127.1` for connections to the host's network address, another one for loopback; measured on the host itself), so the LAN allow-list rejects nobody and clients share the per-client limits] → Accepted by the operator: `homebuddy-edge` states it, the README says that homeBuddy must never be port-forwarded or opened over IPv6, and the allow-list and limits stay for engines that keep source addresses.
- [A device that does not trust the CA shows a certificate error; HSTS then prevents clicking through] → Browsers ignore HSTS sent over an untrusted certificate, so a first visit is not locked out; the README explains installing `homebuddy-ca.crt` on Windows, Android, and iOS before first use.
- [`include` behavior across Compose versions (duplicate external declarations, `env_file` per include)] → Task 1.1 proves it on Compose v5.7 before any other task; decision 2 has a fallback; the bootstrap requires Compose ≥ 2.20.
- [`up --wait` and one-shot containers: older Compose versions report a completed one-shot as a failure] → Verified in task 1.1; if affected, the script waits with `--wait` on long-running services only.
- [Memory limits too low make JVMs or Kafka get OOM-killed] → Starting values above; verification runs an upload and a sync of every UI under `docker stats`, and limits are raised where the peak exceeds 80%.
- [No outbound access breaks a component that silently needs it (for example a JVM fetching a timezone or a schema)] → Verification exercises every user flow with the internal networks; a needed exception changes `homebuddy-container-hardening` explicitly.
- [Docker's default address pools are exhausted on the workstation (41 networks, most of them from other projects), so no network without an explicit subnet can be created, and Compose cannot create its own networks] → Found in task 1.1, not covered by decision 2. The choice belongs to the operator (free the pool by removing unused networks of other projects, or enlarge the engine's `default-address-pools`, or pin subnets for homeBuddy networks). Resolved on this PC (task 2.4): the operator approved removing the 13 unused homeBuddy networks (legacy and shared); 24 networks of other work were kept, and 14 of 14 probe networks could then be created. The bootstrap does not yet detect pool exhaustion and print that choice; that remains open.
- [authBuddy trusts forwarded headers only from `172.16.0.0/12`; behind a UI with a `192.168.x.x` address, all devices would share that UI's rate-limit counter] → The bootstrap gives the identity networks fixed subnets in that range (decision 2). A home network or VPN that itself uses `172.16.101.0/24` or `172.16.102.0/24` would collide with them.
- [The allowed container inspect (`GET /containers/{id}/json`) returns every container's environment, including database passwords, to Alloy] → Accepted: log collection needs it. Only Alloy can reach the proxy, Alloy has no outbound access and publishes no port, and the proxy accepts no other client.
- [Root CI now depends on the service repositories' default branches] → Intended: it catches cross-repository breakage early. A red root CI after a service merge points to the conflicting key.

## Migration Plan

1. Implement the three per-service changes and this change on branches named after their changes; verify the full stack locally from the branches (`homebuddy up --build`).
2. Merge the per-service pull requests, then the root pull request (the order between repositories matters only for CI, which reads the default branches).
3. On the PC: pull the root repository and run `scripts/homebuddy.ps1 up`. The script generates the CA and starts everything. Import `secrets/tls/homebuddy-ca.crt` on each device, and add the DNS entries the script prints.

Rollback: `scripts/homebuddy.ps1 down`, check out the previous commits of the four repositories, and start the stacks the old way.

## Open Questions

- The exact helper image for OpenSSL. Chosen in task 2.1: `alpine/openssl:3.5.10`, pinned by digest. Any image with OpenSSL ≥ 3 and `stat` works.
- Final memory and PID limits per container. Settled in task 6.2: the starting values of decision 8 stay.
