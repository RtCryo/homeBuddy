# Proposal

## Why

One homeBuddy account works in every product, but the user has to enter its password in each of them: every product has its own sign-in form and keeps the token in browser storage that no other host can read. calendarBuddy and voiceBuddy even ask again in every new tab. The family expects to sign in once.

## What Changes

- **One place to sign in.** authBuddy gets its own pages at `auth.<HOMEBUDDY_DOMAIN>` for signing in and creating an account. The products no longer have such pages and never see a password.
- **One sign-in for all products.** A product without a sign-in sends the browser to authBuddy. If the browser is already signed in, it comes straight back without a form.
- **Remembered for 30 days.** A browser stays signed in until it has not been used for 30 days, and for at most 90 days.
- **Sign out means everywhere.** Signing out in one product ends the sign-in of this browser. Other open products follow within 15 minutes. Other devices stay signed in.
- **Shorter tokens.** User tokens live for at most 15 minutes instead of 24 hours and are renewed in the background. They are no longer kept in browser storage.
- **BREAKING:** `POST /auth/login` and `POST /auth/register` stop returning a token. This happens in a last step, after every product has moved.
- Product APIs do not change: they validate the same tokens in the same way.

## Capabilities

### New Capabilities

- `homebuddy-single-sign-on`: Signing in once at authBuddy, how a product obtains and renews tokens, how long a sign-in lasts, and signing out everywhere.

### Modified Capabilities

- `homebuddy-identity-contract`: Limits the lifetime of user tokens to 15 minutes.
- `homebuddy-edge`: Adds the `auth.` hosts, extends the server certificate to ten names, and applies the stricter rate limit to password requests instead of every authentication request.
- `homebuddy-deployment`: Limits what products forward to authBuddy, and adds the network `authbuddy-identity` for authBuddy's pages.
- `homebuddy-ui-family`: Moves the authentication pages to authBuddy and adds their neutral palette, slate `#475569`.

## Coordinated per-service changes

The per-service changes are created in their repositories as the first task of this change; the links resolve from then on.

| Order | Repository | Change | Delivers |
|---|---|---|---|
| 1 | root | this change | `auth.` routes and certificate names, network `authbuddy-identity`, rate limits, documentation |
| 1 | authBuddy | [`add-sign-in-service`](../../../../authBuddy/openspec/changes/archive/2026-12-30-add-sign-in-service/proposal.md) | Sign-in sessions, authorization codes, renewal, sign-out, and the new container `authbuddy-ui` |
| 2 | calendarBuddy | [`adopt-single-sign-on`](../../../../calendarBuddy/openspec/changes/archive/2026-12-30-adopt-single-sign-on/proposal.md) | Sign-in through authBuddy, renewal, sign-out; own forms removed |
| 2 | finanzBuddy | [`adopt-single-sign-on`](../../../../finanzBuddy/openspec/changes/archive/2026-12-30-adopt-single-sign-on/proposal.md) | The same |
| 2 | voiceBuddy | [`adopt-single-sign-on`](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-adopt-single-sign-on/proposal.md) | The same for the settings pages |
| 3 | authBuddy | [`remove-direct-sign-in`](../../../../authBuddy/openspec/changes/archive/2026-12-30-remove-direct-sign-in/proposal.md) | The old endpoints no longer return tokens |

**Rollout order:** the root change and authBuddy go first and together. Then the three products follow in any order, each on its own; until a product has moved, its old form keeps working. authBuddy's last step comes after all of them.

## Non-goals

- Signing in to Grafana with the homeBuddy account. It keeps its own administrator sign-in.
- Signing out other devices, and a list of signed-in devices.
- Changing or resetting a password, two-factor sign-in, passkeys, and sign-in through Google or others.
- Separate accounts or roles for family members.
- Access for applications outside homeBuddy.

## Impact

- **Root:** `traefik/dynamic/`, `scripts/homebuddy.sh` and `.ps1` with their tests, `docker-compose.build.yml`, authBuddy's Grafana dashboard, `README.md`, `docs/ARCHITECTURE.md`.
- **authBuddy:** new tables and endpoints, a new image `authbuddy-ui`, Compose file, release workflow, metrics, documentation.
- **finanzBuddy, calendarBuddy:** the UI and its `nginx.conf`. APIs and databases do not change.
- **voiceBuddy:** the settings pages and the server's forwarding to authBuddy. The embedding contract stays at version 1.
- **Operator:** a DNS entry for `auth.<HOMEBUDDY_DOMAIN>` on every other device, and one more `homebuddy up`. The certificate authority stays the same, so no device installs anything.
- **Coordination:** [`add-server-speech`](../2026-12-30-add-server-speech/proposal.md) is archived; this change has taken over its text in the requirements that both change in `homebuddy-deployment` and `homebuddy-edge`. [`adopt-calendar-ui-style`](../2026-12-30-adopt-calendar-ui-style/proposal.md) changes the same requirement about shared anatomy in `homebuddy-ui-family`. The change that is archived later takes over the text of the earlier one first.
- **Users:** sign in once more after the update. Password managers have saved the password for the product hosts and may not offer it on the new host.
