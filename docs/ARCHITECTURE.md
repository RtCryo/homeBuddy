# homeBuddy architecture

This is the system map across homeBuddy services. Service internals are documented in each repository's own `docs/ARCHITECTURE.md`. Normative rules live in the root capabilities under [`openspec/specs/`](../openspec/specs/); the design rationale is recorded in the archived [`establish-homebuddy-platform`](../openspec/changes/archive/2026-11-05-establish-homebuddy-platform/design.md) change.

Status: the platform rollout is complete and verified end to end. authBuddy issues the shared account tokens ([`add-identity-service`](../authBuddy/openspec/changes/archive/2026-11-04-add-identity-service/proposal.md)), finanzBuddy accepts them ([`adopt-homebuddy-identity`](../finanzBuddy/openspec/changes/archive/2026-11-05-adopt-homebuddy-identity/proposal.md)), and calendarBuddy is built on them ([`add-calendar-buddy`](../calendarBuddy/openspec/changes/archive/2026-11-05-add-calendar-buddy/proposal.md)).

## Services and ownership

| Service | Repository | Owns | Consumes |
|---|---|---|---|
| authBuddy | `authBuddy/` | Accounts, credentials, sign-in pages, sign-in sessions, signing keys, token issuance, JWKS | — |
| finanzBuddy | `finanzBuddy/` | Documents, transactions, categories, tags, rules; local user projection | authBuddy tokens and JWKS |
| calendarBuddy | `calendarBuddy/` | Family members, appointments, recurrence; local account projection | authBuddy tokens and JWKS |
| voiceBuddy | `voiceBuddy/` | Voice widget, voice settings, provider keys, usage | authBuddy tokens and JWKS; the products' MCP tools; OpenAI Realtime or Claude (Anthropic) |
| androidBuddy | `androidBuddy/` | The Android app: a window onto the products' pages, no data and no product functions | The pages at `calendar.`, `auth.`, and `voice.` |

Each service owns its own database (PostgreSQL; voiceBuddy a SQLite volume). Services do not read each other's databases. Every service verifies tokens against authBuddy, and voiceBuddy calls the products' tools with the user's token; no product depends on voiceBuddy.

## Topology

One Compose project, `homebuddy` (the root [`docker-compose.yml`](../docker-compose.yml)), includes the `docker-compose.yml` of every service repository and adds the root services. Each included file resolves paths from its own folder and interpolates from its own `.env`. Compose service keys equal container names. Normative rules: root capabilities `homebuddy-stack`, `homebuddy-deployment`, `homebuddy-edge`, and `homebuddy-container-hardening`.

```
home network ──80/443──► homebuddy-traefik            the only container with host ports
                           ├─ finanz.<domain>     ──► finanzbuddy-ui   ─┬─ /api/auth/ ──► auth (authBuddy)
                           │                                            └─ /api/      ──► finanzbuddy-api-gateway
                           ├─ calendar.<domain>   ──► calendarbuddy-ui ─┬─ /api/auth/ ──► auth (authBuddy)
                           │                                            ├─ /api/      ──► calendarbuddy-calendar-api
                           │                                            └─ /voice/    ──► voicebuddy-app
                           ├─ voice.<domain>      ──► voicebuddy-app   ──── /api/auth/ ──► auth (authBuddy)
                           ├─ auth.<domain>       ──► authbuddy-ui     ──── /api/auth/ ──► auth (authBuddy)
                           └─ monitoring.<domain> ──► homebuddy-grafana
                                                       (each host also under .localhost)

finanzbuddy-api-gateway ────JWKS (cached)──► auth:8080/.well-known/jwks.json   over finanzbuddy-identity
calendarbuddy-calendar-api ─JWKS (cached)──► auth:8080/.well-known/jwks.json   over calendarbuddy-identity
voicebuddy-app ──────────────JWKS (cached)──► auth:8080/.well-known/jwks.json   over voicebuddy-identity
voicebuddy-app ──MCP──► calendarbuddy-calendar-api:8080/mcp                     over calendarbuddy-voice
voicebuddy-app ──► voicebuddy-egress:8443 ──► api.openai.com:443                over voicebuddy-backend
voicebuddy-app ──► voicebuddy-egress:8444 ──► api.anthropic.com:443             over voicebuddy-backend
calendarbuddy-calendar-api ──► calendarbuddy-egress:8443 ──► oauth2 and www.googleapis.com:443  over calendarbuddy-google
voicebuddy-app ──sound, text──► voicebuddy-speech:8080 (recognizes and speaks) over voicebuddy-backend
browser ◄──WebRTC audio and events──► OpenAI (not through homeBuddy)
browser ───HTTPS───► api.open-meteo.com, geocoding-api.open-meteo.com (calendarBuddy weather, not through homeBuddy)
Android app ──443──► homebuddy-traefik                                          like any device, without DNS

homebuddy-grafana ──► homebuddy-prometheus ─┬─ authbuddy-auth-service                  over authbuddy-metrics
                                            ├─ finanzbuddy-api-gateway, -parser-service,
                                            │  -kafka-exporter                         over finanzbuddy-metrics
                                            ├─ calendarbuddy-calendar-api              over calendarbuddy-metrics
                                            ├─ voicebuddy-app:8081                     over voicebuddy-metrics
                                            └─ homebuddy-traefik:8082                  over homebuddy-traefik-metrics

homebuddy-grafana ──► homebuddy-loki ◄── homebuddy-alloy ◄── homebuddy-docker-socket-proxy ◄── Docker API

homebuddy-grafana ──► homebuddy-tempo ◄─OTLP gRPC─ homebuddy-alloy:4318 ◄─OTLP/HTTP── application components
                                                                                      over <service>-metrics
```

### Networks

| Network | Internal | Created by | Members |
|---|---|---|---|
| `homebuddy-ingress` | no | Compose (root) | `homebuddy-traefik` |
| `homebuddy-edge` | yes | bootstrap | `homebuddy-traefik`, `finanzbuddy-ui`, `calendarbuddy-ui`, `voicebuddy-app`, `authbuddy-ui`, `homebuddy-grafana` |
| `finanzbuddy-identity` | yes | bootstrap | `finanzbuddy-api-gateway`, `finanzbuddy-ui`, `authbuddy-auth-service` (alias `auth`) |
| `calendarbuddy-identity` | yes | bootstrap | `calendarbuddy-calendar-api`, `calendarbuddy-ui`, `authbuddy-auth-service` (alias `auth`) |
| `voicebuddy-identity` | yes | bootstrap | `voicebuddy-app`, `authbuddy-auth-service` (alias `auth`) |
| `authbuddy-identity` | yes | bootstrap | `authbuddy-ui`, `authbuddy-auth-service` (alias `auth`) |
| `voicebuddy-embed` | yes | bootstrap | `voicebuddy-app`, `calendarbuddy-ui` |
| `calendarbuddy-voice` | yes | bootstrap | `voicebuddy-app`, `calendarbuddy-calendar-api` |
| `voicebuddy-metrics` | yes | bootstrap | `homebuddy-prometheus`, `homebuddy-alloy`, `voicebuddy-app` |
| `voicebuddy-backend` | yes | Compose (voiceBuddy) | `voicebuddy-app`, `voicebuddy-egress`, `voicebuddy-speech` |
| `voicebuddy-egress` | **no** | Compose (voiceBuddy) | `voicebuddy-egress` |
| `calendarbuddy-google` | yes | Compose (calendarBuddy) | `calendarbuddy-calendar-api`, `calendarbuddy-egress` |
| `calendarbuddy-egress` | **no** | Compose (calendarBuddy) | `calendarbuddy-egress` |
| `authbuddy-metrics` | yes | bootstrap | `homebuddy-prometheus`, `homebuddy-alloy`, `authbuddy-auth-service` |
| `finanzbuddy-metrics` | yes | bootstrap | `homebuddy-prometheus`, `homebuddy-alloy`, `finanzbuddy-api-gateway`, `finanzbuddy-parser-service`, `finanzbuddy-kafka-exporter` |
| `calendarbuddy-metrics` | yes | bootstrap | `homebuddy-prometheus`, `homebuddy-alloy`, `calendarbuddy-calendar-api` |
| `authbuddy-backend` | yes | Compose (authBuddy) | `authbuddy-auth-service`, `authbuddy-postgres` (alias `postgres`) |
| `finanzbuddy-backend` | yes | Compose (finanzBuddy) | `finanzbuddy-api-gateway` (alias `api-gateway`), `finanzbuddy-parser-service`, `finanzbuddy-postgres` (alias `postgres`), `finanzbuddy-kafka` (alias `kafka`), `finanzbuddy-kafka-exporter`, `finanzbuddy-minio` (alias `minio`) |
| `calendarbuddy-backend` | yes | Compose (calendarBuddy) | `calendarbuddy-calendar-api`, `calendarbuddy-postgres` (alias `postgres`) |
| `homebuddy-backend` | yes | Compose (root) | `homebuddy-prometheus`, `homebuddy-grafana`, `homebuddy-loki`, `homebuddy-tempo`, `homebuddy-alloy` |
| `homebuddy-docker-api` | yes | Compose (root) | `homebuddy-docker-socket-proxy`, `homebuddy-alloy` |
| `homebuddy-traefik-metrics` | yes | Compose (root) | `homebuddy-traefik`, `homebuddy-prometheus` |

Networks that Compose creates carry the project prefix on the engine (for example `homebuddy_finanzbuddy-backend`). Only three networks have outbound access, each with one member: `homebuddy-ingress` (Traefik), `voicebuddy-egress`, and `calendarbuddy-egress` (the relays). A UI never joins a backend network, so it cannot reach a database. A product API is reachable only from its own UI, over its identity network, from the central Prometheus and Alloy, over its metrics network, and, if it offers voice control, from voiceBuddy over `<service>-voice`. `homebuddy-volume-init` has no network.

The identity networks have fixed subnets, `finanzbuddy-identity` `172.16.101.0/24`, `calendarbuddy-identity` `172.16.102.0/24`, `voicebuddy-identity` `172.16.103.0/24`, and `authbuddy-identity` `172.16.104.0/24`, because authBuddy trusts forwarded client addresses only from `172.16.0.0/12`. The engine chooses the other subnets.

## Bootstrap

[`scripts/homebuddy.sh`](../scripts/homebuddy.sh) and [`scripts/homebuddy.ps1`](../scripts/homebuddy.ps1) are equivalent (`init`, `up [--build]`, `down`, `status`). `init` checks Docker and Compose (2.20 or later), clones missing repositories, creates or completes every `.env` (values marked `@generate` in an example get a random secret; existing lines are never rewritten), creates the authBuddy signing key and the TLS files when missing, appends the host fact `DOCKER_SOCKET_GID` to the root `.env`, and creates the shared networks as internal with the label `org.homebuddy.managed=true`, the identity networks with their fixed subnets. It re-creates a shared network that differs when no container is attached to it. `up` runs `init` and then `docker compose up -d --wait` for every long-running service. OpenSSL runs in a pinned helper container without network access and without bind mounts.

`up --build` adds [`docker-compose.build.yml`](../docker-compose.build.yml), which builds every application component from the working trees and tags it `<service>-<component>:dev`. It publishes nothing more.

## Edge and TLS

`homebuddy-traefik` is the only entry point. It runs as UID 65532 without capabilities, takes its routes from [`traefik/`](../traefik/) through the file provider, and has no Docker socket, dashboard, or API.

- **Entry points.** `web` (`:8080`, host port 80) only redirects to HTTPS; `websecure` (`:8443`, host port 443); `internal` (`:8082`, ping and metrics), which is not published and is reachable only over `homebuddy-traefik-metrics`. That network works both ways: Traefik can query Prometheus there, which is why the Prometheus administration and lifecycle APIs stay disabled. Host ports bind to `HOMEBUDDY_BIND_ADDRESS` (default `0.0.0.0`).
- **Routes.** `finanz.`, `calendar.`, `voice.`, `auth.`, and `monitoring.` under `HOMEBUDDY_DOMAIN` (default `homebuddy.home.arpa`) and under `localhost`, to the UIs of finanzBuddy and calendarBuddy, voiceBuddy, authBuddy's UI, and Grafana. Nothing else is routed.
- **Protection.** Allow-list of private source ranges, security headers (the microphone is allowed on the calendar hosts only), per-client request and concurrency limits, a stricter limit on the two requests that carry a password, `/api/auth/login` and `/api/auth/register`, on every host (counted for each product's host; authBuddy's own limit covers all of them), body limits (16 MiB for finanzBuddy, 1 MiB elsewhere), timeouts, and a JSON access log without headers. Two routes have no body limit in Traefik, because it would also collect their answers and delay the sound: `/voice/` on the calendar hosts, where `calendarbuddy-ui` (1 MiB) and `voicebuddy-app` limit the body, and `POST /api/settings/speech-sample` on the voice hosts, where `voicebuddy-app` does (256 KiB).
- **TLS.** TLS 1.2 and 1.3 with forward-secret AEAD suites and strict SNI. The bootstrap creates a CA (EC P-256, 10 years, `pathlen:0`, name constraints for `HOMEBUDDY_DOMAIN` and `localhost`) and a server certificate (397 days, the ten host names). The certificate is renewed within 30 days of expiry or when the names change; the CA is replaced only when the domain leaves its constraints. Both live in `secrets/tls/` (ignored by Git). The server certificate and key are Compose file secrets of Traefik only; `ca.key` is never mounted.
- **Client addresses.** UIs take the client address from `X-Forwarded-For` of the edge. authBuddy trusts that header only from loopback and `172.16.0.0/12`, which is why the identity networks have fixed subnets in that range. Behind Rancher Desktop, every connection arrives from an internal address of Rancher Desktop (`192.168.127.1` for connections to the host's network address): the allow-list cannot tell clients apart there, and all per-client limits are shared. homeBuddy must never be exposed to the internet.

## Container hardening

Every container runs with `no-new-privileges`, all capabilities dropped, a non-root user, a read-only root file system (writable paths are named volumes or `tmpfs` mounts), memory and PID limits, a pinned image version, `json-file` log rotation (`10m`, 3 files), a healthcheck, and `restart: unless-stopped`. No container is privileged or uses a host namespace or device. The only networks with outbound access are the two named under [Networks](#networks). Host paths are bind-mounted read-only and only from the workspace, except the Docker socket of the socket proxy. Secrets arrive through Git-ignored `.env` files and mounted secret files. [`scripts/ci/check-hardening.sh`](../scripts/ci/check-hardening.sh) checks these rules in CI for the default and build modes.

Exceptions, also recorded in [`security/hardening-exceptions.json`](../security/hardening-exceptions.json):

| Container | Exception | Reason |
|---|---|---|
| `homebuddy-volume-init` | runs as root with `CHOWN`, `FOWNER`, `DAC_OVERRIDE`; no healthcheck | One-shot that hands the Tempo and Alloy volumes to their users, then exits; it has no network |
| `homebuddy-loki` | no healthcheck | The image is distroless: no tool in it can run one |
| `homebuddy-tempo` | no healthcheck | The image is distroless: no tool in it can run one |

**Docker socket.** Only `homebuddy-docker-socket-proxy` mounts it, read-only, and forwards only the allow-listed read requests: container list, inspect, logs, events, network list, version, and ping. Inspect includes each container's environment, so Alloy can read every container's secrets. Its single other network member is Alloy.

## Monitoring

The root compose runs the only Prometheus (`homebuddy-prometheus`) and the only Grafana (`homebuddy-grafana`) of a host. Their configuration and every provisioned dashboard live in the root [`monitoring/`](../monitoring/) folder, with one dashboards subfolder per service. Normative rules: root capability `homebuddy-monitoring`.

- **Metrics networks.** Each service has an internal network `<service>-metrics`, created by the bootstrap, shared only by the central Prometheus, the central telemetry collector (`homebuddy-alloy`, see [Tracing](#tracing)), and that service's application components and scrape targets. This keeps product APIs unreachable from other stacks. Prometheus and Alloy join no identity or backend network and not `homebuddy-edge`.

- **Scrape convention.** `voicebuddy-app` serves `/metrics` on its own port 8081, which neither Traefik nor a product proxy uses. Jobs are named `<service>-<component>`, target a container name, and carry a lowercase `service` label: `authbuddy-auth-service`, `finanzbuddy-api-gateway`, `finanzbuddy-parser-service`, `finanzbuddy-kafka-exporter`, `calendarbuddy-calendar-api`, `voicebuddy-app`, `homebuddy-traefik` (on its internal entry point), and `homebuddy-prometheus`. Spring services expose `/actuator/prometheus` on port 8080; it is not reachable through any UI proxy or Traefik route.
- **Grafana portal.** One folder per service (`homeBuddy`, `authBuddy`, `finanzBuddy`, `calendarBuddy`, `voiceBuddy`); the home dashboard is the homeBuddy overview with the state of every target. Dashboards and the datasource are provisioned and read-only. Sign-in uses the built-in admin account with `GRAFANA_ADMIN_PASSWORD`; there is no anonymous access or sign-up.
- **Access.** Grafana is reached only through Traefik at `https://monitoring.<HOMEBUDDY_DOMAIN>/` (or `monitoring.localhost`), with HTTPS-only session cookies. Prometheus is not routed and publishes no port.
- **Retention.** 15 days of samples in the `prometheus-data` volume.
- **New services.** A new service adds its metrics network, scrape jobs, and dashboards folder here and in `monitoring/` in its umbrella change.

## Logging

The root compose also runs the only log store (`homebuddy-loki`) and the only log collector (`homebuddy-alloy`) of a host. Their configuration lives in [`monitoring/loki/`](../monitoring/loki/) and [`monitoring/alloy/`](../monitoring/alloy/). Normative rules: root capability `homebuddy-logging`.

- **Log flow.** Docker API → Alloy → Loki → Grafana. Alloy reads stdout and stderr of every container whose name starts with `homebuddy-`, `authbuddy-`, `finanzbuddy-`, `calendarbuddy-`, or `voicebuddy-` through `homebuddy-docker-socket-proxy` (Alloy has no Docker socket), picks up containers started later, and ignores every other container. Services only log to stdout and stderr; no service stack changes or joins a root network for logging.
- **Labels.** `service` (`authbuddy`, `finanzbuddy`, `calendarbuddy`, `voicebuddy`, `homebuddy`, taken from the container name prefix and equal to the metric `service` label), `component` (container name without its `<service>-` prefix), `container`, and `stream` (`stdout` or `stderr`). No label comes from log content; Loki detects log levels into structured metadata only.
- **Retention.** 15 days in the `loki-data` volume; Alloy keeps its read positions in `alloy-data`.
- **Loki outages.** Alloy retries a batch without limit (backoff up to one minute), so lines written while Loki is down arrive once it returns. Restarting Alloy during a Loki outage loses the batch it holds in memory; the experimental `loki.write` WAL does not replay it in Alloy v1.22 and is not used.
- **Access.** Loki runs without authentication and is therefore on `homebuddy-backend` only: neither Loki nor Alloy publishes a host port, and Traefik does not route them. Logs are read in Grafana, behind its sign-in: datasource `Loki` and the dashboard `homeBuddy Logs` in the `homeBuddy` folder, linked from the overview.
- **Secrets.** Services never log passwords, tokens, signing keys, session cookies, or full request or response bodies. Loki runs at log level `warn`, because at `info` it logs the text of every query, which would store searched-for values in Loki.
- **Docker log rotation.** Every container uses `json-file` with `max-size: 10m` and `max-file: 3`.

## Tracing

The root compose also runs the only trace store (`homebuddy-tempo`) of a host; Alloy (`homebuddy-alloy`) is the only trace receiver. Configuration lives in [`monitoring/tempo/`](../monitoring/tempo/) and [`monitoring/alloy/`](../monitoring/alloy/). Normative rules: root capability `homebuddy-tracing`.

- **Trace flow.** Component → OTLP over HTTP to `http://homebuddy-alloy:4318/v1/traces` over its own `<service>-metrics` network → Alloy (removes `http.request.header.authorization`, `http.request.header.cookie`, `http.response.header.set-cookie`, and any attribute whose key contains `password`, `token`, or `secret`; clears span status messages and drops `exception.message` and `exception.stacktrace` from spans and span events, keeping `exception.type`; batches) → OTLP gRPC to `homebuddy-tempo:4317` on `homebuddy-backend` → Grafana. No service joins a root network for tracing.
- **Isolation.** On the metrics networks only Alloy's port 4318 is reachable; its own HTTP server (UI, debug, `/metrics`) listens on `127.0.0.1:12345`. Tempo joins only `homebuddy-backend`, so no service can resolve it or read another service's traces through its query API.
- **Convention.** Resource attributes `service.name` = `<service>-<component>` (the scrape job name: `authbuddy-auth-service`, `finanzbuddy-api-gateway`, `finanzbuddy-parser-service`, `calendarbuddy-calendar-api`, `voicebuddy-app`) and `service.namespace` = the lowercase service name. W3C Trace Context on every HTTP call and in Kafka record headers; finanzBuddy's outbox stores the upload's context, so an upload is one trace from `api-gateway` through Kafka and `parser-service` back to the status callback. Spring Boot components use the OpenTelemetry starter, with the export endpoint set only in Compose.
- **Sampling.** Every request is sampled by default (probability 1.0). Operators lower it per component with a variable in that service's `.env` (`AUTH_SERVICE_TRACING_SAMPLING_PROBABILITY`, `API_GATEWAY_TRACING_SAMPLING_PROBABILITY`, `PARSER_SERVICE_TRACING_SAMPLING_PROBABILITY`, `CALENDAR_API_TRACING_SAMPLING_PROBABILITY`); downstream components follow the caller's decision.
- **Privacy.** Spans carry no passwords, tokens, cookies, `Authorization` headers, bodies, e-mail addresses, or financial values; span names use route templates. Alloy's scrubbing is a second line of defense. Tempo runs at log level `warn`, so searched-for values are not logged.
- **Retention.** 15 days (`block_retention: 360h`) in the `tempo-data` volume. Tempo's metrics generator runs only the `local-blocks` processor, keeping every span kind (`filter_server_spans: false`), so TraceQL metrics (rate, errors, duration) work without writing to Prometheus and include `parser-service`'s Kafka consumer spans; metric queries may span the whole retention (`query_frontend.metrics.max_duration: 360h`). The `homeBuddy Traces` dashboard counts server and consumer spans. The one-shot `homebuddy-volume-init` container hands the volume to Tempo's user before Tempo starts, and the Alloy volume to Alloy's user.
- **Outages.** Components drop spans they cannot export and only log warnings; requests are unaffected. Alloy keeps no persistent trace queue.
- **Trace-log links.** Spring Boot writes `[<traceId>-<spanId>]` into every log line inside a trace. The `Loki` datasource turns it into a link to the trace (derived field `TraceID`), and the `Tempo` datasource links each span to the Loki lines of its `service` that contain the trace id (±5 minutes).
- **Access.** Neither Tempo nor Alloy publishes a host port, and Traefik does not route them. Traces are read in Grafana, behind its sign-in: datasource `Tempo` and the dashboard `homeBuddy Traces` in the `homeBuddy` folder, linked from the overview.
- **New services.** A new service's umbrella change attaches Alloy to the service's metrics network and includes a per-service change that exports traces following `homebuddy-tracing`.

## Voice control

Normative rules: root capability `homebuddy-voice`, added by the change [`add-homebuddy-voice`](../openspec/changes/archive/2026-12-28-add-homebuddy-voice/proposal.md); its design holds the rationale. The second provider, Claude, is added by the change [`add-claude-voice-provider`](../openspec/changes/archive/2026-12-28-add-claude-voice-provider/proposal.md), and speech on the homeBuddy computer by [`add-server-speech`](../openspec/changes/archive/2026-12-30-add-server-speech/proposal.md).

- **Conversation.** A signed-in product page loads voiceBuddy's widget through its own `/voice/` proxy. `voicebuddy-app` checks the token and the limit and opens a session with the selected provider. The API key or subscription token never reaches a browser.
  - **All in one.** OpenAI hears and speaks itself; audio flows between the browser and OpenAI.
  - **Composed.** homeBuddy turns speech into text and speaks the answers; Claude works with the text. `voicebuddy-app` runs one Claude Code process per conversation, at most three, with the owner's own subscription. The modes were added by the change [`add-composed-voice-mode`](../openspec/changes/archive/2026-12-29-add-composed-voice-mode/proposal.md).
- **Speech.** In the composed mode devices only record and play. `voicebuddy-speech` recognizes (Parakeet) and speaks (Pokka) for English, Russian, Ukrainian, German, and French, on the computer's processor. It is a component of voiceBuddy without a volume or a published port, only `voicebuddy-app` calls it, and it has no account and no provider key. Its only network is the internal `voicebuddy-backend`: it has no route to the internet, though it shares that network with the egress relay and could so reach the relay's two provider hosts. If it fails or is too slow, the conversation ends or is refused with a message; nothing takes over, and the all-in-one mode keeps working. See voiceBuddy's [speech service](../voiceBuddy/docs/server-speech.md).
- **Sound.** In the composed mode the sound passes through the product's `/voice/` proxy, `voicebuddy-app`, and `voicebuddy-speech`, in memory only and only during a conversation. The microphone travels as short requests of at most 8,000 bytes, which a product's nginx keeps in memory, and the answers as a stream that neither Traefik nor the proxy collects. Text passes through `voicebuddy-app` in memory only. Nothing of either is stored or logged. `voicebuddy-app` and `voicebuddy-speech` write no core dumps and ask for no swap; where the Docker host has no swap accounting, as with Rancher Desktop here, the swap limit has no effect.
- **Actions.** Each product offers its actions as MCP tools on `/mcp` of its API, reachable over `<service>-voice` with the user's token and not routed by Traefik or a UI proxy. voiceBuddy is the only client. Its product list comes from its Compose file, not from the settings.
- **Confirmation.** A product declares for each data-changing tool whether it runs at once or is previewed first. A previewed call is shown in the widget's window, with texts from the product, and there are two kinds; a missing or unknown kind, and a tool marked as destructive, count as critical. A request that holds both kinds is critical as a whole.
  - **Critical** (deletions, series changes, member removal): runs only after a press. It is discarded after 60 seconds, by Cancel, or when the conversation ends.
  - **Review** (only additions that are easy to undo; today calendarBuddy's new appointment): runs after a press, after a spoken yes, or after 15 seconds of silence. Cancel or a spoken no discards it. Once anything is noticed from the user, time no longer confirms it, and after something that could not be understood the assistant asks once. In the composed mode the user's words must clearly agree; in the all-in-one mode only the assistant's instructions say so. Added by the change [`ask-again-after-unclear-answer`](../openspec/changes/archive/2026-12-30-ask-again-after-unclear-answer/proposal.md).

  voiceBuddy enforces who may confirm: the model cannot confirm a critical action, and can confirm a review only after the user has spoken since the window opened. Added by the change [`review-voice-appointments`](../openspec/changes/archive/2026-12-30-review-voice-appointments/proposal.md). calendarBuddy declares its review since 2.5.0. While such a release runs, voiceBuddy must not be rolled back alone to a release before 2.1.0: roll calendarBuddy back first.
- **Egress.** `voicebuddy-egress` is a TCP relay with two fixed destinations: port 8443 to `api.openai.com:443` and port 8444 to `api.anthropic.com:443`. It refuses a TLS connection that names another server, and `voicebuddy-app` validates the provider's certificate through it.
- **Adding a product.** Its umbrella change adds `<service>-voice` (and, for the button, the UI to `voicebuddy-embed`, the microphone on its hosts, and a route for `/voice/` without Traefik's body limit, which the UI's proxy then has to set) and registers the endpoint; see voiceBuddy's [connecting guide](../voiceBuddy/docs/connecting-a-product.md).
- **Button placement.** The widget's button floats in the lower right corner and by default reserves room at the end of the page. A product may set its distances and that room with `--homebuddy-voice-right`, `--homebuddy-voice-bottom`, and `--homebuddy-voice-space`; one that reserves less keeps its controls clear of the button itself. calendarBuddy does so, so that its calendar fills the window. The embedding contract stays at version 1, and a release of voiceBuddy without these properties ignores them. Added by the change [`refine-voice-button-placement`](../openspec/changes/archive/2026-12-29-refine-voice-button-placement/proposal.md). Further optional properties set its size, colors, and a centered place, as calendarBuddy does in its bar. The widget tells a product that asks for it when a conversation begins and ends, so calendarBuddy does not switch to the time and weather meanwhile.

## Google Calendar

calendarBuddy may synchronize the family's appointments with the main calendar of one Google account, so that phones and "Hey Google" can use them; it is off until switched on. The way out is `calendarbuddy-egress`, a TCP relay to `oauth2.googleapis.com` and `www.googleapis.com` only, and the calendar API itself reaches nothing outside. Service behavior: [calendarBuddy](../calendarBuddy/docs/ARCHITECTURE.md#google-calendar), change [`add-google-calendar-sync`](../openspec/changes/archive/2027-01-02-add-google-calendar-sync/proposal.md).

## Android app

Normative rules: root capability `homebuddy-android`, added by the change [`add-homebuddy-android`](../openspec/changes/archive/2026-12-31-add-homebuddy-android/proposal.md); its design holds the rationale. The app's internals are in androidBuddy's [architecture](../androidBuddy/docs/ARCHITECTURE.md).

- **What it is.** A window onto the pages the products serve, meant for a tablet that hangs on the wall. It implements no product function and calls no product API, so it adds no server component, network, route, or port.
- **Name resolution.** The tablet needs no DNS entry: a proxy inside the app, on the loopback address only, connects the names under `HOMEBUDDY_DOMAIN` to the address of the homeBuddy computer. TLS stays between the app's web engine and Traefik.
- **Trust.** The tablet needs no installed certificate: the app is built for one installation with its CA, which alone counts for `HOMEBUDDY_DOMAIN`. A new server certificate from the same CA changes nothing; a new CA needs a new build.
- **Products.** It opens the products listed in its address rules (today calendarBuddy, with sign-in and voice settings) and allows the microphone to calendarBuddy only. A product must be ready for a board before it is added.

## Delivery and releases

Normative rules: root capability `homebuddy-delivery`. Every repository runs one CI workflow (`ci.yml`) on pull requests to `main` and pushes to `main`; its `ci` job is the single required check, together with the pull-request title check. Pull requests are squash-merged and titled with Conventional Commits.

androidBuddy is versioned like the services, but a release is a tag and its notes only: the app contains one installation's CA, so each installation builds it (`androidBuddy/scripts/install.ps1`). Each service repository is versioned as one unit (one SemVer version for all of its components) by release-please. The release pull request proposes the next version and the `CHANGELOG.md` entries; merging it tags `vX.Y.Z`, creates the GitHub Release, and builds and pushes every image of the repository in the same workflow run, each with a build provenance attestation. Tags `X.Y.Z` are never overwritten, and no image is tagged `latest`. The root repository is not released.

```
pull request (Conventional Commits title) ──► ci ──► squash merge to main
main ──► release-please keeps the release pull request ──► merge ──► tag vX.Y.Z + GitHub Release
                                                                      └─► build, push, and attest every image
operator: set <SERVICE>_VERSION in .env ──► scripts/homebuddy.sh up
```

### Image registry

| Repository | Image (`ghcr.io/rtcryo/…`) | Version variable |
|---|---|---|
| authBuddy | `authbuddy-auth-service` | `AUTHBUDDY_VERSION` |
| authBuddy | `authbuddy-ui` | `AUTHBUDDY_VERSION` |
| finanzBuddy | `finanzbuddy-api-gateway` | `FINANZBUDDY_VERSION` |
| finanzBuddy | `finanzbuddy-parser-service` | `FINANZBUDDY_VERSION` |
| finanzBuddy | `finanzbuddy-ui` | `FINANZBUDDY_VERSION` |
| calendarBuddy | `calendarbuddy-calendar-api` | `CALENDARBUDDY_VERSION` |
| calendarBuddy | `calendarbuddy-ui` | `CALENDARBUDDY_VERSION` |
| voiceBuddy | `voicebuddy-app` | `VOICEBUDDY_VERSION` |
| voiceBuddy | `voicebuddy-speech` | `VOICEBUDDY_VERSION` |

Images are `linux/amd64`, tagged `X.Y.Z` and `X.Y` (the latter moves to the newest patch of a minor version; deployments pin `X.Y.Z`), and the packages are public. The service Compose files reference them by `image:` with the version variable and do not build; the root build mode builds from source and tags the result `<service>-<component>:dev`. The root stack (Traefik, Prometheus, Grafana, Loki, Alloy, Tempo, the socket proxy) uses upstream images and has no version variable. A new service adds its images and variable to this table and its components to `docker-compose.build.yml` in its umbrella change.

Rollout order: authBuddy first, because the product services verify tokens against it, then finanzBuddy and calendarBuddy, then voiceBuddy. Rollback is setting the previous released version and running `up` again, between releases made for the central stack. Releases from before it cannot run in it; going back to them means restoring the previous commits of all four repositories (see the root README).

## Identity contract (summary)

- Issuer: authBuddy only. RS256 JWT with `kid`; claims `iss=homebuddy-auth`, `sub` = account UUID, `email`, `aud` = service names (`finanzbuddy`, `calendarbuddy`, `voicebuddy`), `iat`, `exp`. Tokens live for 15 minutes.
- Consumers verify via JWKS, refresh on unknown `kid`, require issuer and their own audience, and map `sub` to a local projection. No service other than authBuddy issues user tokens.
- One account is one family; everyone signed in with it has full access in every product.

## Signing in

Normative rules: root capability `homebuddy-single-sign-on`, added by the change [`add-single-sign-on`](../openspec/changes/archive/2026-12-30-add-single-sign-on/proposal.md); its design holds the rationale. authBuddy's part is described in its own [architecture](../authBuddy/docs/ARCHITECTURE.md#single-sign-on).

```
product page ──no token──► auth.<base>/api/auth/authorize ──no session──► sign-in page
     ▲                                  │ session
     └── /auth/callback#code&state ◄────┘
product page ──code, verifier──► /api/auth/token   on its own host ──► token (15 minutes, in memory) + renewal cookie
             ──renewal cookie──► /api/auth/refresh on its own host ──► new token
             ──renewal cookie──► /api/auth/logout  on its own host ──► the sign-in of this browser ends
```

- **One sign-in.** authBuddy keeps the sign-in of a browser in its database, for 30 days without use and at most 90 days. The session cookie stays on the auth host; each product host has a renewal cookie of its own, which scripts cannot read and which is sent only to `/api/auth/`. The hosts under `HOMEBUDDY_DOMAIN` and those under `localhost` are two separate groups.
- **Signing out** in one product or at the auth host ends all of it. A token that was already issued works until it expires, at most 15 minutes later. Other devices stay signed in.
- **Passwords** are accepted from the auth host's own pages only, and no endpoint returns a token for one. authBuddy 3.0.0 therefore needs version 3.0.0 or later of every product; to set a product back, set authBuddy back to 2.2.0 first.

## Host ports

| Container | Host ports |
|---|---|
| `homebuddy-traefik` | 80 (redirect to HTTPS), 443 |

No other container publishes a port, in any mode. A new service claims none.

## Naming

- Containers: `<service>-<component>`, equal to the Compose service key (for example `calendarbuddy-postgres`). Root containers use `homebuddy-`: `homebuddy-traefik`, `homebuddy-prometheus`, `homebuddy-grafana`, `homebuddy-loki`, `homebuddy-alloy`, `homebuddy-tempo`, `homebuddy-docker-socket-proxy`, and the one-shot `homebuddy-volume-init`.
- Networks: see [Networks](#networks).
- Volumes (engine names carry the prefix `homebuddy_`): `prometheus-data`, `grafana-data`, `loki-data`, `alloy-data`, `tempo-data`, `authbuddy-postgres-data`, `finanzbuddy-postgres-data`, `finanzbuddy-minio-data`, `finanzbuddy-kafka-data`, `calendarbuddy-postgres-data`, `voicebuddy-data`.
- Root `.env`: `HOMEBUDDY_DOMAIN`, `HOMEBUDDY_BIND_ADDRESS`, `GRAFANA_ADMIN_PASSWORD`, `DOCKER_SOCKET_GID`.
