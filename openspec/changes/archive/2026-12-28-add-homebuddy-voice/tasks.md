# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service changes.

## 1. Preparation

- [x] 1.1 Have the owner create the empty GitHub repository `RtCryo/voiceBuddy`, then clone it to `voiceBuddy/`, run `openspec init`, and add an `AGENTS.md` modeled on calendarBuddy's. Verify that `git -C voiceBuddy remote -v` shows the repository and `openspec list` works there.
- [x] 1.2 Propose the per-service changes, each on its own branch: authBuddy [`add-voice-audience`](../../../../authBuddy/openspec/changes/archive/2026-12-28-add-voice-audience/proposal.md), voiceBuddy [`add-voice-buddy`](../../../../voiceBuddy/openspec/changes/archive/2026-12-28-add-voice-buddy/proposal.md), calendarBuddy [`add-calendar-voice-control`](../../../../calendarBuddy/openspec/changes/archive/2026-12-28-add-calendar-voice-control/proposal.md). They reference the root capabilities and specify only service behavior, following design.md decisions 1 to 9, 11, and 12. Verify that `openspec validate <change> --strict` passes in each repository and the three links resolve.

## 2. authBuddy: `add-voice-audience`

- [x] 2.1 Verify that the authBuddy change is implemented: a new token contains the audiences `finanzbuddy`, `calendarbuddy`, and `voicebuddy`, its Compose file joins `voicebuddy-identity` with the alias `auth`, and its tests pass.
- [x] 2.2 Verify after its release that sign-in to finanzBuddy and calendarBuddy works with old and new tokens.

## 3. voiceBuddy: `add-voice-buddy`

- [x] 3.1 Verify the end-to-end spike before further work: with the owner's key and consent, a throwaway page opens a `gpt-realtime-2.1-mini` conversation through the SDP relay; its tool calls run through a throwaway Node MCP client against a stateless Spring Boot MCP endpoint with a bearer token; tools are added to the running session; a late confirmation result is reported; the user interrupts; and usage including cached tokens is read. Verify that the observed requests, events, latency, and cost are recorded in the voiceBuddy change's design, and update decisions 1, 2, 4, and 6 here if they differ.
- [x] 3.2 Verify that the repository has the CI baseline, release configuration, and Compose file of `homebuddy-delivery` and `homebuddy-container-hardening`, and that its `ci` check passes.
- [x] 3.3 Verify the settings and session API: tests cover token checks, field validation, encrypted write-only keys, limit, prices, duplicate usage reports, and retention, and no response or log contains the key or a user token.
- [x] 3.4 Verify the provider contract: the same contract tests pass for the OpenAI adapter and the simulated token-type provider.
- [x] 3.5 Verify the MCP client with two simulated products: discovery, loading and unloading of another product's tools, a tool without confirmation declaration not being offered, preview, single-use confirmation bound to account and conversation, expiry, repeated call ids, 401, timeout, and an unavailable product.
- [x] 3.6 Verify the widget: tests cover every scenario of `homebuddy-voice` for conversation and confirmation with the simulated provider, including spoken yes, cancel, timeout, several actions in one window, partial failure, and page actions. An accessibility check reports no violation.
- [x] 3.7 Verify the settings web service in the browser: enter, test, replace, and remove a key; change every setting; switch a product off and see its reachability; read the usage page; and check its palette and layout at 360 px and 1440 px against `homebuddy-ui-family`.
- [x] 3.8 Verify the egress relay: `voicebuddy-app` reaches `api.openai.com` with a valid certificate, and no other destination directly or through the relay.
- [x] 3.9 Verify that the documentation covers architecture, the guide for connecting further products (MCP tools, previews, embedding), and the guide for adding a provider, and that the first release publishes its image.

## 4. Root workspace

- [x] 4.1 Add voiceBuddy to `repos.txt`, `.gitignore`, `README.md`, `AGENTS.md`, and `CLAUDE.md`, and update `docs/ARCHITECTURE.md` (services, topology, networks, edge, images, identity, naming, and a "Voice control" section). Verify that `scripts/repos.sh status` and `scripts/repos.ps1 status` list it identically and the document matches `docker compose config`.
- [x] 4.2 Include voiceBuddy in `docker-compose.yml` and `docker-compose.build.yml`, attach Prometheus and Alloy to `voicebuddy-metrics`, and add the networks (`voicebuddy-identity`, `voicebuddy-embed`, `voicebuddy-metrics`, `calendarbuddy-voice`) and the two certificate names to `homebuddy.sh` and `homebuddy.ps1` in one commit. Verify that the parity test passes in bash, PowerShell 5.1, and PowerShell 7, that a six-name certificate is renewed with the same CA, that a second `up` changes nothing, and that `auth` and `calendarbuddy-calendar-api` resolve from `voicebuddy-app` with the authBuddy and calendarBuddy branches checked out.
- [x] 4.3 Add the `voice.` routes with the stricter limit on `/api/auth/`, and allow the microphone for the calendar hosts only. Verify the headers of all four hosts with `curl` and that `/metrics` on the voice host reaches no metrics and `/mcp` on every host reaches no MCP endpoint.
- [x] 4.4 Update the hardening check so that `voicebuddy-egress` may be non-internal with exactly one member. Verify that it passes, and that it fails when `voicebuddy-app` joins that network in a scratch copy.
- [x] 4.5 Add voiceBuddy to log collection, scraping, the overview, and a dashboard folder. Verify that its target is up and that logs, a trace, and dashboard values appear after a test conversation.
- [ ] 4.6 Document setup in `README.md`: OpenAI key and project limit, DNS entry, signing in again, and privacy. Verify by following it on this machine.

## 5. calendarBuddy: `add-calendar-voice-control`

- [x] 5.1 Verify the MCP endpoint: tests cover each tool and preview of design.md decision 7, strict schemas and declarations, 401 without a valid token, isolation between two accounts, time zone and daylight-saving changes, one occurrence and whole series, default duration and participants, version conflicts, and errors equal to those of the REST API.
- [x] 5.2 Verify that the shared series examples pass in both the Java and the TypeScript test suite, and that the existing REST tests pass unchanged.
- [x] 5.3 Verify the embedding: the button appears on every signed-in page and not on the sign-in pages, the calendar and family pages refresh after a voice change, an open edit dialog keeps its input, and calendarBuddy works with voiceBuddy stopped.

## 6. Verification of the whole system

- [x] 6.1 Run a scripted set of at least 30 spoken commands in Russian, German, and English against the real calendar with a test account, covering every tool, `show_calendar`, relative dates, missing details, and corrections. Verify that at least 90 % reach the right result, that no critical action runs without a press, and record results and average cost per dialog in design.md. If the target is missed, compare with `gpt-realtime-2.1` and let the owner choose the default.
- [x] 6.2 Verify the dialog the owner described: ask to delete three appointments, see all three in one window, hear the request to confirm, say "yes" (nothing happens), press Confirm (all three are deleted and the calendar updates).
- [x] 6.3 Verify on desktop Chrome, Edge, and Firefox, Android Chrome, and iPhone Safari: microphone permission, interruption, no echo loop, window usable by touch, and release of the microphone on every way a conversation can end.
- [x] 6.4 Verify limit and usage: with a low daily limit, a running conversation ends and a new one is refused; compare one day's estimate with OpenAI's usage page and record the difference.
- [x] 6.5 Verify isolation and privacy: every "does not resolve" scenario of the deltas, and a search of logs, traces, metrics, and voiceBuddy's database for spoken words, appointment titles, member names, tokens, and the key finds nothing.
- [x] 6.6 Verify that finanzBuddy is unchanged, shows no button, and that its pages may not use the microphone.

## 7. Completion

- [x] 7.1 Archive the per-service changes, then this change, and open the pull requests afterwards. Merge the authBuddy, calendarBuddy, and root pull requests together, as described in design.md (Migration Plan). Verify that `openspec validate --all --strict` passes in the root and `openspec/specs/homebuddy-voice/spec.md` exists.
