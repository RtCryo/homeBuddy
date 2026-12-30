# Spec Delta

## MODIFIED Requirements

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
