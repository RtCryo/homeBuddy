# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service changes.

## 1. Preparation

- [x] 1.1 Propose the per-service changes, each on its own branch: authBuddy `add-sign-in-service` and `remove-direct-sign-in`; calendarBuddy, finanzBuddy, and voiceBuddy `adopt-single-sign-on`. They reference `homebuddy-single-sign-on` and specify only service behavior. Verify that `openspec validate <change> --strict` passes in each repository and the links in proposal.md resolve.

## 2. Root workspace

- [x] 2.1 Add the network `authbuddy-identity` (`172.16.104.0/24`) and the names `auth.<HOMEBUDDY_DOMAIN>` and `auth.localhost` to `homebuddy.sh` and `homebuddy.ps1` in one commit, including the DNS line that `up` prints. Verify that the parity test passes in bash, PowerShell 5.1, and PowerShell 7, that a certificate with eight names is renewed by the same CA, and that a second `up` changes nothing.
- [x] 2.2 Verify with `docker compose config` that authBuddy's included Compose file receives `HOMEBUDDY_DOMAIN` from the root `.env`, with the default and with another value. If it does not, update design decision 8 before continuing.
- [x] 2.3 Add the `auth.` routes to `authbuddy-ui` and apply the stricter limit to `/api/auth/login` and `/api/auth/register` on every host. Verify with `curl` that the auth hosts send the required security headers, that fast password requests get 429, that 30 renewals in one second do not, and that auth-service's metrics, health, and JWKS paths are not reachable through any host.
- [x] 2.4 Add `authbuddy-ui` to `docker-compose.build.yml`. Verify that `homebuddy up --build` starts it and that the hardening check passes with the new container.
- [x] 2.5 Update `docs/ARCHITECTURE.md` (topology, networks, edge, images, identity contract, sign-in flow) and `README.md` (DNS entry before the update, one sign-in, what signing out does, password managers). Verify that the document matches `docker compose config` and that every link resolves.

- [x] 2.6 Adapt authBuddy's Grafana dashboard: `authbuddy_tokens_issued_total` now counts every renewal, so show sign-ins, renewals by outcome, and ended sessions by reason in its place. Verify with test data that every panel shows values and that no panel presents renewals as sign-ins.

## 3. authBuddy: `add-sign-in-service`

- [x] 3.1 Verify the endpoints: tests cover every scenario of `homebuddy-single-sign-on` for codes, renewal, duration (with a simulated clock), sign-out, origins, and parallel renewals, and `POST /auth/login` still works as before for products that have not moved.
- [x] 3.2 Verify the pages in the browser: sign in, create an account, wrong password, rate limit, authBuddy unavailable, and opening the auth host directly, at 360 px and 1440 px, by keyboard, and with an accessibility check that reports no violation. Verify that the palette's documented pairs meet WCAG 2.2 AA.
- [ ] 3.3 Verify the container: `authbuddy-ui` joins only `homebuddy-edge` and `authbuddy-identity`, the release publishes its image, and the client address reaches authBuddy's rate limit.
  - The networks and the published images were checked in the installation. Telling client addresses apart was not: on a Rancher Desktop host all devices share one address, as README.md says.

## 4. Products: `adopt-single-sign-on`

- [ ] 4.1 Verify calendarBuddy: its forms are gone, old addresses `/login` and `/register` lead into the new flow, the requested page opens after signing in, an open dialog survives a renewal, and old tokens are removed from browser storage. Verify that the voice button works in a conversation longer than 15 minutes, or up to the configured maximum if that is shorter.
  - Everything except the long conversation was checked in the installation. The widget asks for the current token before every request, and a server test covers a renewal during a conversation; a real conversation across a renewal is still to be held.
- [x] 4.2 Verify finanzBuddy the same way, including a statement upload that starts shortly before the token expires.
  - The upload was checked in finanzBuddy's own change over a throttled connection: one document exists after the repetition.
- [x] 4.3 Verify voiceBuddy's settings pages the same way, and that its server forwards only the exchange, renewal, and sign-out, with cookies, origin, and client address.
- [ ] 4.4 Verify the mixed state in the installation: with one product moved and the others not, all of them can be used, and the moved product can be set back to its previous version.
  - All products of the previous versions worked with authBuddy 2.2.0. A state with only one product moved was not set up in the installation, and it can no longer occur with authBuddy 3.0.0.

## 5. authBuddy: `remove-direct-sign-in`

- [x] 5.1 After all three products run in the installation, verify that no endpoint on any host returns a token for a password, that `JWT_EXPIRATION_MS` can no longer extend a token beyond 15 minutes, and that every product still signs in.
  - Checked with authBuddy 3.0.0 on all eight product and auth hosts. `JWT_EXPIRATION_MS` is still in the installation's `.env` and has no effect; tokens live for 900 seconds.

## 6. Verification of the whole system

- [ ] 6.1 Verify one sign-in for all three products under `HOMEBUDDY_DOMAIN` and under `localhost` on desktop Chrome, Edge, and Firefox, and under `HOMEBUDDY_DOMAIN` on Android Chrome and iPhone Safari, including a new tab and a restart of the browser.
  - Checked under both names in Chrome, and under `localhost` in Edge, including a new tab and, in Chrome, a restart of the browser. Firefox, an Android device, and an iPhone are still to be checked.
- [x] 6.2 Verify signing out: with all products open, sign out in each product and at the auth host in turn. The others lead to the sign-in page within 16 minutes, and a second device stays signed in.
  - After signing out in finanzBuddy, open tabs of the others led to the sign-in page after 14 minutes. Signing out in calendarBuddy, voiceBuddy, and at the auth host was checked by opening the products again.
- [x] 6.3 Verify resilience: restart authBuddy while forms with input are open in every product. Nothing is lost and nobody has to sign in.
  - Checked in all three products: typed input stayed for 17 minutes across a restart of authBuddy and a renewal.
- [x] 6.4 Verify privacy: search all logs, traces, metrics, and authBuddy's database for the session cookie, renewal cookies, codes, PKCE verifiers, and tokens of a test sign-in. Nothing is found.
  - 54 values of the test sign-ins were searched in every container log, Loki, Tempo, Prometheus, and a dump of the database.

## 7. Completion

- [x] 7.1 Compare the deltas with `openspec/specs/` again, including changed sentences; the text of `add-server-speech` is taken over already. If `adopt-calendar-ui-style` is archived by then, take over its text in the shared requirements of `homebuddy-ui-family` first. Then archive the per-service changes, then this change, and open each pull request after its change is archived, in the order of the Migration Plan in design.md. Verify that `openspec validate --all --strict` passes in the root and `openspec/specs/homebuddy-single-sign-on/spec.md` exists.
