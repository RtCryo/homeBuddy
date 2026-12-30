# Spec Delta

## MODIFIED Requirements

### Requirement: HTTP traffic is limited and hardened
Traefik SHALL apply to every route: response headers `Strict-Transport-Security` (at least one year), `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin`, and a `Permissions-Policy` that disables camera, geolocation, and payment, and disables the microphone except for the own origin of a product that embeds voice control according to `homebuddy-voice` (in this change only calendarBuddy); removal of `Server` and `X-Powered-By` response headers; a per-client rate limit; a limit on concurrent requests per client; a maximum request body size (16 MiB on finanzBuddy for statement uploads, 1 MiB elsewhere, except on the routes that carry sound); and read, write, and idle timeouts that close slow or idle connections. Requests to `/api/auth/` on a product host SHALL have a stricter per-client rate limit than other paths. Traefik's access log SHALL be written to standard output as JSON and SHALL NOT contain the `Authorization`, `Cookie`, or `Set-Cookie` headers.

The routes that carry sound are `/voice/` on the hosts of a product that embeds voice control and the request for voiceBuddy's voice sample (`POST /api/settings/speech-sample`) on the voice hosts. There Traefik SHALL NOT limit the body, because its limit also holds back every answer until it is complete, and SHALL pass answers on as they arrive. Every other rule of this requirement SHALL apply to them. Instead, the product's proxy SHALL refuse a request body of more than 1 MiB, and voiceBuddy SHALL refuse a body above its own limit on every route that reads one, a limit that SHALL be at most 1 MiB. Both SHALL do so whether or not the request states its length.

#### Scenario: Security headers
- **WHEN** a browser loads any page through Traefik
- **THEN** the response carries the required security headers and no `Server` header

#### Scenario: Brute force against sign-in
- **WHEN** one client sends sign-in requests faster than the stricter limit
- **THEN** Traefik answers the excess requests with 429 before they reach the UI or authBuddy, and clients that Traefik receives with another source address are not affected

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
- **WHEN** a browser loads a page from the calendar hosts and from the finanz, voice, and monitoring hosts
- **THEN** only the calendar hosts' `Permissions-Policy` allows the microphone, for their own origin only

#### Scenario: Oversized body on a route that carries sound
- **WHEN** a client sends a body of 2 MiB to a path under `/voice/` on a calendar host, or asks for the voice sample on a voice host with such a body, with or without `Content-Length`
- **THEN** it is refused with 413 by the product's proxy or by voiceBuddy, and nothing is processed

#### Scenario: Answers with sound
- **WHEN** voiceBuddy streams the sound of a long sentence or of the voice sample through Traefik
- **THEN** the client receives the first sound while the rest is still being made
