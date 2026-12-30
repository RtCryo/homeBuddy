# Design

## Context

See proposal.md for the motivation. What shapes the approach today:

- `POST /auth/login` returns a 24-hour token that is valid for all three audiences. authBuddy is stateless and does not remember a sign-in.
- finanzBuddy keeps the token in `localStorage`; calendarBuddy and voiceBuddy keep it in `sessionStorage`. Both are separate for every host.
- Each product already forwards `/api/auth/` on its own host to authBuddy: nginx in finanzBuddy and calendarBuddy, server code in voiceBuddy that allows only `login` and `register`.
- Everything is served under `<name>.<HOMEBUDDY_DOMAIN>` and under `<name>.localhost`. Browsers may treat two `*.localhost` hosts as different sites, and a cookie for the parent `localhost` is not reliable.
- Traefik never reaches an API. authBuddy trusts forwarded client addresses only from `172.16.0.0/12`.
- On Rancher Desktop all clients share one source address and therefore one rate limit.
- The voice widget reads the token through a synchronous function that the product provides.

The owner decided that signing out applies to all products, and that a sign-in lasts 30 days without use and at most 90 days.

## Goals / Non-Goals

**Goals:**
- The same flow works under `HOMEBUDDY_DOMAIN` and under `localhost`, without cookies shared between hosts.
- Product APIs, the token's claims, and the voice embedding contract stay as they are.
- Products can move one at a time, and each can go back to its previous version until the last step.

**Non-Goals:**
- A complete OpenID Connect provider. The flow follows OAuth 2.0 with PKCE, but has no discovery document, ID token, scopes, or client registration.

## Decisions

### 1. Redirect to authBuddy with an authorization code and PKCE

```
product page (no token)
  └─ POST /api/auth/refresh on its own host ── 200 ──► token, done
                                            └─ 401 ──► go to https://auth.<base>/api/auth/authorize
                                                         ?client_id&redirect_uri&state&code_challenge
auth host: session cookie valid? ── no ──► sign-in page ──► continue
                                 └─ yes ─► redirect to https://<product>.<base>/auth/callback#code&state
product page: POST /api/auth/token (code, code_verifier) on its own host
  └─► token in the response, renewal cookie for this host
```

The product derives `<base>` from its own host name, so a visit through `localhost` stays on `localhost`. authBuddy knows the three clients and accepts only their exact callback addresses, built from `HOMEBUDDY_DOMAIN` and `localhost`.

A code is valid once, for 60 seconds, and only with the client, callback, and PKCE challenge it was issued for. It comes back in the URL fragment, which browsers send to no server, so it cannot appear in an access log. `state` and the page to return to stay in `sessionStorage` for the duration of the flow; the return path goes through each product's existing `safeReturnPath` check.

Alternatives considered:
- *One cookie with the token for the parent domain:* every host below it would receive the token, including Grafana. It is not dependable on `localhost`, and the APIs would need protection against cross-site requests.
- *Authentication in Traefik (forward auth):* Traefik would have to reach authBuddy, and the products would still need a token for their APIs.
- *Keycloak or a similar product:* one more large service and an account migration for three known clients.
- *Spring Authorization Server:* it would provide code and PKCE, but not the renewal cookie per host or the common sign-out, which are most of the work. The authBuddy change may still choose it, provided that it meets this contract.

### 2. A renewal cookie on each product's own host

Exchanging a code also sets a cookie on the product's host: `__Secure-homebuddy-renewal`, `HttpOnly`, `Secure`, `SameSite=Strict`, `Path=/api/auth/`. It holds a random value that is bound to the client and to the sign-in session. `POST /api/auth/refresh` returns a new token as long as the session is active. Because of the path, the cookie reaches neither the product's API nor voiceBuddy's `/voice/`.

The renewal value is not replaced on each use. Several tabs renew in parallel, and replacing it would sign users out at random. It cannot be read by scripts, works for one product only, and ends with the session.

authBuddy requires the `Origin` header on every state-changing request that carries a cookie, and it must be the origin of the client the cookie belongs to. On the auth host it must be the auth host itself.

Alternatives considered:
- *Renewal through a hidden frame of the auth host:* the edge forbids framing, and browsers block such cookies between sites.
- *Cross-origin requests to the auth host:* needs CORS and fails where `localhost` hosts count as different sites.
- *Tokens that live for 24 hours without renewal:* signing out would not reach the other products for a day.

### 3. Tokens live for 15 minutes, in memory only

A product keeps the token in memory and renews it when less than one minute is left, when the page becomes visible again, and once when an API answers 401. A new tab or a reload starts with a renewal, so no redirect is visible. Parallel callers in one tab share one renewal.

Only a 401 from the renewal means "signed out". When authBuddy cannot be reached or answers 5xx, the product keeps the page and tries again, so a restart of authBuddy does not lose input. The synchronous function for the voice widget returns the token in memory, so its contract does not change.

The audiences stay as they are: a product's token must also be accepted by voiceBuddy and by the products voiceBuddy relays it to.

### 4. Sessions are stored in authBuddy's database

Three tables: sessions, codes, and renewals. Cookies and codes are random values of at least 256 bits, and only their hashes are stored. Sessions survive a restart. Expired rows are deleted regularly.

The session cookie on the auth host is `__Host-homebuddy-session`, `HttpOnly`, `Secure`, `SameSite=Lax`; `Lax` is required because a product's redirect may come from another site. Every authorization and renewal counts as use of the session. A renewal happens on a product's host and cannot extend a cookie of the auth host, so both cookies last until the session's 90-day limit, and authBuddy alone enforces the 30 days.

### 5. Sign-out ends the session, from any product

`POST /api/auth/logout` on the product's host identifies the session through the renewal cookie and ends it with all its renewals and unused codes. The product then clears what it holds and goes to the sign-in page. No chain of redirects through the other products is needed: their next renewal gets 401. An issued token stays valid until it expires, which is where the 15 minutes come from. Checking every API request against authBuddy would close this gap but make every product depend on authBuddy for every request.

A later change that adds password changes must end the account's sessions.

### 6. authBuddy's pages run in their own container

`authbuddy-ui` serves the sign-in and registration pages with nginx and forwards `/api/auth/` to `auth`, like the UIs of finanzBuddy and calendarBuddy. It joins `homebuddy-edge` and the new network `authbuddy-identity` with the subnet `172.16.104.0/24`, where auth-service has the alias `auth`.

Serving the pages from auth-service would save a container of a few megabytes, but auth-service would have to join `homebuddy-edge`. Then Traefik, Grafana, and every UI could reach all of its endpoints, including metrics.

The pages follow the calendarBuddy anatomy, the shared reference since [`adopt-calendar-ui-style`](../archive/2026-12-30-adopt-calendar-ui-style/design.md), with the neutral palette slate `#475569`, because they belong to no product. They name the product the user came from. Opened directly while signed in, the auth host shows links to the products and a sign-out button.

### 7. The strict rate limit covers password requests only

Today the limit of 1 request per second with bursts of 10 covers all of `/api/auth/`. Page loads now cause renewals there, and with one shared client address a few open tabs could lock the family out. The strict limit therefore applies to `/api/auth/login` and `/api/auth/register` on every host; the other paths get the ordinary limit. authBuddy's own limit per address and email stays. Codes and cookies cannot be guessed at any rate the ordinary limit allows.

The rule names the five harmless paths and is strict for everything else under `/api/auth/`, and for every path with `auth` and an encoded slash. Traefik keeps `%2F` while nginx resolves it, so a rule that names only the two password paths could be bypassed. Traefik counts separately for every router, so per product host.

### 8. `HOMEBUDDY_DOMAIN` reaches authBuddy through Compose

authBuddy's Compose file uses `${HOMEBUDDY_DOMAIN:-homebuddy.home.arpa}`. An included file should see the root project's variables in addition to its own `.env`; task 2.2 verifies this before anything depends on it. The value is not added to authBuddy's `.env.example`, so that it has one source.

## Risks / Trade-offs

- [authBuddy becomes necessary for using products, not just for signing in] → An open page works until its token expires and then keeps trying without losing the page. A reload needs authBuddy. Accepted, because everything runs on one machine.
- [A renewal cookie copied from a device works until the session ends] → `HttpOnly`, one product, one path, hashes in the database, and sign-out ends it.
- [Another host under `HOMEBUDDY_DOMAIN` can plant a renewal cookie in a browser that has none, so the user works in somebody else's account without noticing] → Accepted by the owner on 2026-12-30. It takes control of a host in the home domain, which holds only homeBuddy's own hosts and is reachable only at home, and it reveals none of the user's stored data. Only a `__Host-` cookie prevents it, and that needs `Path=/`, which would send the cookie with every request to the product instead of `/api/auth/` only.
- [A shared computer now opens every product after one sign-in] → Intended. Sign-out ends all of them; the README says so.
- [Endless redirects when the exchange fails, for example with blocked cookies] → A failed callback shows an error with a button and never restarts by itself.
- [A device without the new DNS entry can no longer sign in] → `up` prints the entry, the README names it as a step before the update, and the old forms work until a product has moved.
- [Unsaved input is lost when a sign-in ends during editing] → As today. It happens less often because renewal does not interrupt the page.
- [`add-server-speech` changed requirements that this change also modifies] → It is archived, and the deltas of `homebuddy-deployment` and `homebuddy-edge` hold its text. `openspec archive` refuses to drop a scenario but does not notice changed sentences, so the text is compared by hand again before archiving.

## Migration Plan

1. Add the DNS entry for `auth.<HOMEBUDDY_DOMAIN>` on every device.
2. Release authBuddy with the new endpoints. The old endpoints keep returning 24-hour tokens. Merge the root change with authBuddy's Compose change, because it needs the new network, and run `homebuddy up`.
3. Release the products one after another. Each deletes its old token from browser storage; users sign in once at the auth host, and every further product that has moved opens without a form.
4. When all three run in the installation, release authBuddy without direct sign-in.

**Rollback:** before step 4, set a product's previous version and run `up`; its own form works again. After step 4, go back to the previous authBuddy version first. The new tables are additions, so the older version runs with them.
