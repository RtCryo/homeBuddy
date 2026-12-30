# homebuddy-edge Specification

## Purpose
Defines the central Traefik as the only entry point into homeBuddy: which hosts it serves, how it terminates TLS with a local certificate authority, who may connect, and the HTTP protections it applies before a request reaches a UI or Grafana.

## Requirements

### Requirement: One Traefik is the only entry point
The root stack SHALL run exactly one Traefik (`homebuddy-traefik`), without a Compose profile, and it SHALL be the only homeBuddy container that publishes host ports. It SHALL publish port 443 for HTTPS and port 80 only to redirect to HTTPS, both on the address in `HOMEBUDDY_BIND_ADDRESS` (default `0.0.0.0`, so that devices in the home network can connect; `127.0.0.1` restricts homeBuddy to the host). No service repository SHALL define a Traefik. Traefik SHALL take its routes from configuration files tracked in the root repository and SHALL NOT have access to the Docker API. Its dashboard and API SHALL be disabled, and its health and metrics endpoints SHALL NOT be reachable through ports 80 or 443.

#### Scenario: Port scan from the home network
- **WHEN** another device in the home network scans the homeBuddy host
- **THEN** only ports 80 and 443 answer for homeBuddy

#### Scenario: HTTP is redirected
- **WHEN** a browser requests `http://finanz.<HOMEBUDDY_DOMAIN>/`
- **THEN** it receives a permanent redirect to `https://finanz.<HOMEBUDDY_DOMAIN>/` and no application content

#### Scenario: Traefik internals are not exposed
- **WHEN** a client requests `/dashboard/`, `/api/rawdata`, `/ping`, or `/metrics` on any homeBuddy host name
- **THEN** none of them is answered by Traefik's dashboard, API, ping, or metrics handler

#### Scenario: Restrict homeBuddy to this PC
- **WHEN** the operator sets `HOMEBUDDY_BIND_ADDRESS=127.0.0.1` and runs `up`
- **THEN** homeBuddy is reachable from the host and refuses connections from other devices

### Requirement: Hosts are derived from one domain
Traefik SHALL route `finanz.<HOMEBUDDY_DOMAIN>` to finanzBuddy's UI, `calendar.<HOMEBUDDY_DOMAIN>` to calendarBuddy's UI, `voice.<HOMEBUDDY_DOMAIN>` to voiceBuddy, `auth.<HOMEBUDDY_DOMAIN>` to authBuddy's UI, and `monitoring.<HOMEBUDDY_DOMAIN>` to the central Grafana, and SHALL route `finanz.localhost`, `calendar.localhost`, `voice.localhost`, `auth.localhost`, and `monitoring.localhost` the same way for the host itself. `HOMEBUDDY_DOMAIN` SHALL default to `homebuddy.home.arpa`. Traefik SHALL route nothing else: requests for any other host name, for an IP address, or without SNI SHALL be rejected without reaching a container. Traefik SHALL route only to product UIs, authBuddy's UI, voiceBuddy, which serves its UI and API from one container, and Grafana; it SHALL NOT route to any metrics endpoint and SHALL NOT route to any other API, database, broker, object storage, Prometheus, Loki, Tempo, Alloy, or authBuddy's API directly.

#### Scenario: Open a product from a phone
- **WHEN** a phone in the home network that resolves `calendar.homebuddy.home.arpa` to the host and trusts the homeBuddy CA opens `https://calendar.homebuddy.home.arpa`
- **THEN** calendarBuddy's UI loads without a certificate warning

#### Scenario: Unknown host or bare IP
- **WHEN** a client connects to `https://<host IP>/` or with the host name `example.com`
- **THEN** the TLS handshake fails or a 404 is returned, and no UI or Grafana content is served

#### Scenario: API not routed directly
- **WHEN** a client tries every homeBuddy host name with the paths and ports of a product API, authBuddy, or Prometheus
- **THEN** only requests under a product UI's `/api/` or `/voice/` path, under `/api/auth/` of authBuddy's UI, or under voiceBuddy's own `/api/` or `/voice/` path, reach an API

#### Scenario: Open the voice settings
- **WHEN** a device in the home network that trusts the homeBuddy CA opens `https://voice.homebuddy.home.arpa`
- **THEN** voiceBuddy's settings web service loads without a certificate warning

#### Scenario: Open the sign-in page
- **WHEN** a device in the home network that trusts the homeBuddy CA opens `https://auth.homebuddy.home.arpa`
- **THEN** authBuddy's UI loads without a certificate warning

### Requirement: TLS uses a local, name-constrained certificate authority
The bootstrap defined by `homebuddy-stack` SHALL create a homeBuddy certificate authority once per machine and a server certificate signed by it whose subject alternative names are exactly the ten host names served by Traefik. The CA certificate SHALL carry name constraints that permit only `HOMEBUDDY_DOMAIN` and `localhost` names, so that its key cannot issue a certificate valid for any other domain. The bootstrap SHALL renew the server certificate when it expires within 30 days or its names no longer match `HOMEBUDDY_DOMAIN`, and SHALL create a new CA, with a warning that every device must import it again, only when `HOMEBUDDY_DOMAIN` is outside the CA's name constraints. The CA's private key SHALL NOT be mounted into any container. Traefik SHALL accept only TLS 1.2 and 1.3 with forward-secret AEAD cipher suites and SHALL require SNI matching a served host. The CA certificate SHALL be provided as a file the operator can install on devices, with instructions in the README.

#### Scenario: Old TLS version
- **WHEN** a client offers only TLS 1.1
- **THEN** the handshake fails

#### Scenario: Domain changed
- **WHEN** the operator changes `HOMEBUDDY_DOMAIN` to `buddy.home.arpa` and runs `up`
- **THEN** a new CA and server certificate valid for the new names are created, the old CA is no longer used, and the script tells the operator to import the new CA on every device

#### Scenario: Certificate about to expire
- **WHEN** `up` runs 20 days before the server certificate expires
- **THEN** a new server certificate signed by the existing CA is in use, and devices that trust the CA see no warning

#### Scenario: Leaked CA cannot impersonate other sites
- **WHEN** a certificate for `bank.example.com` is signed with the homeBuddy CA key
- **THEN** a client that trusts the homeBuddy CA rejects it because of the name constraints

#### Scenario: Update from six names
- **WHEN** `up` runs on a machine whose server certificate lacks the `voice.` and `auth.` names
- **THEN** a server certificate with all ten names signed by the existing CA is in use, and no device has to import a CA again

#### Scenario: Update from eight names
- **WHEN** `up` runs on a machine whose server certificate lacks only the `auth.` names
- **THEN** a server certificate with all ten names signed by the existing CA is in use, and no device has to import a CA again

### Requirement: Only clients from private networks are served
Traefik SHALL serve requests only from source addresses in loopback, RFC 1918 private, IPv4 link-local, IPv6 unique-local, and IPv6 link-local ranges, and SHALL answer every other source with 403 before routing. It SHALL ignore `X-Forwarded-*` and `Forwarded` headers sent by clients and SHALL pass the connecting client's address to the UIs in `X-Forwarded-For` and `X-Real-IP`.

This restriction and every per-client limit act on the source address that Traefik receives. A container engine can hide that address: Rancher Desktop on Windows presents every client with an internal address of the engine. On such a host the restriction rejects nobody and clients share the per-client limits, so the network is the protection (no port forwarding on the router, no inbound IPv6, the host firewall). homeBuddy SHALL NOT be exposed to the internet, and the operator documentation SHALL say what does not work on such a host.

#### Scenario: Request from a public address
- **WHEN** a request reaches Traefik with a public source address, for example after a router port forward on an engine that preserves source addresses
- **THEN** Traefik answers 403 and the request reaches no container

#### Scenario: A host that hides client addresses
- **WHEN** the container engine presents every client to Traefik with an internal address of its own
- **THEN** the clients are served, and the README states that the restriction and separate per-client limits do not work there and that homeBuddy must never be port-forwarded

#### Scenario: Spoofed forwarded header
- **WHEN** a client in the home network sends `X-Forwarded-For: 1.2.3.4`
- **THEN** the UI and authBuddy see the address that Traefik received for the client, not `1.2.3.4`

### Requirement: HTTP traffic is limited and hardened
Traefik SHALL apply to every route: response headers `Strict-Transport-Security` (at least one year), `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin`, and a `Permissions-Policy` that disables camera, geolocation, and payment, and disables the microphone except for the own origin of a product that embeds voice control according to `homebuddy-voice` (in this change only calendarBuddy); removal of `Server` and `X-Powered-By` response headers; a per-client rate limit; a limit on concurrent requests per client; a maximum request body size (16 MiB on finanzBuddy for statement uploads, 1 MiB elsewhere, except on the routes that carry sound); and read, write, and idle timeouts that close slow or idle connections. Requests that carry a password (`/api/auth/login` and `/api/auth/register`) SHALL have a stricter per-client rate limit on every host than other paths, also when the path is written with encoded characters that a UI proxy resolves. The paths of single sign-on (`authorize`, `token`, `refresh`, `logout`, and `session` under `/api/auth/`) SHALL have the ordinary limit, because every page load renews a token there. Traefik's access log SHALL be written to standard output as JSON and SHALL NOT contain the `Authorization`, `Cookie`, or `Set-Cookie` headers.

The routes that carry sound are `/voice/` on the hosts of a product that embeds voice control and the request for voiceBuddy's voice sample (`POST /api/settings/speech-sample`) on the voice hosts. There Traefik SHALL NOT limit the body, because its limit also holds back every answer until it is complete, and SHALL pass answers on as they arrive. Every other rule of this requirement SHALL apply to them. Instead, the product's proxy SHALL refuse a request body of more than 1 MiB, and voiceBuddy SHALL refuse a body above its own limit on every route that reads one, a limit that SHALL be at most 1 MiB. Both SHALL do so whether or not the request states its length.

#### Scenario: Security headers
- **WHEN** a browser loads any page through Traefik
- **THEN** the response carries the required security headers and no `Server` header

#### Scenario: Brute force against sign-in
- **WHEN** one client sends sign-in requests faster than the stricter limit
- **THEN** Traefik answers the excess requests with 429 before they reach the UI or authBuddy, and clients that Traefik receives with another source address are not affected

#### Scenario: Renewals are not mistaken for an attack
- **WHEN** one client address sends 30 token renewals within a second
- **THEN** none of them is answered with 429

#### Scenario: Oversized upload
- **WHEN** a client sends a 20 MiB request body to finanzBuddy
- **THEN** Traefik rejects it with 413 and the body never reaches the UI

#### Scenario: Slow client
- **WHEN** a client opens a connection and sends headers slower than the read timeout allows
- **THEN** Traefik closes the connection

#### Scenario: Tokens are not logged
- **WHEN** a signed-in browser calls a product API through Traefik
- **THEN** the access log line contains the method, host, path, status, and duration, but no `Authorization` or cookie value

#### Scenario: Microphone permission
- **WHEN** a browser loads a page from the calendar hosts and from the finanz, voice, auth, and monitoring hosts
- **THEN** only the calendar hosts' `Permissions-Policy` allows the microphone, for their own origin only

#### Scenario: Oversized body on a route that carries sound
- **WHEN** a client sends a body of 2 MiB to a path under `/voice/` on a calendar host, or asks for the voice sample on a voice host with such a body, with or without `Content-Length`
- **THEN** it is refused with 413 by the product's proxy or by voiceBuddy, and nothing is processed

#### Scenario: Answers with sound
- **WHEN** voiceBuddy streams the sound of a long sentence or of the voice sample through Traefik
- **THEN** the client receives the first sound while the rest is still being made

### Requirement: Traefik is observable without being exposed
Traefik SHALL expose Prometheus metrics and a health endpoint only on an internal entry point that the central Prometheus reaches over the internal network `homebuddy-traefik-metrics`, whose only members are Traefik and Prometheus. Its container healthcheck SHALL use that health endpoint.

#### Scenario: Prometheus scrapes Traefik
- **WHEN** the central Prometheus scrapes job `homebuddy-traefik`
- **THEN** it receives Traefik's request metrics per router, and the target is up

#### Scenario: Metrics from the home network
- **WHEN** a device in the home network requests the metrics path on ports 80 or 443
- **THEN** it does not receive Traefik's metrics
