# Design

## Context

See proposal.md for the motivation and scope. The current state that shapes the approach:

- **Product UIs** are React 19 + Vite apps served by unprivileged nginx. They keep the account token in session storage and call their own API at `/api/`.
- **calendarBuddy's `calendar-api`** (Spring Boot 4.2, Java 25) validates tokens as a resource server and holds validation, recurrence, and version checks in `AppointmentService` and `FamilyMemberService`. Two things exist only in the UI today: converting local times to instants (`dates.ts`) and applying an occurrence's change to its whole series (`series.ts`).
- **MCP on this stack was already tried** for the dropped assistantBuddy plan. According to its design notes, Spring AI 2.1.1 with the MCP Java SDK 2.2.1 served stateless Streamable HTTP on Spring Boot 4.2.0, passed the bearer token and `traceparent`, and answered 401 without a token. The generated schemas lacked `additionalProperties: false`.
- **Containers have no internet access** except Traefik's published ports. Browsers do have it.
- **Traefik denies the microphone** on every host through `Permissions-Policy`. HTTPS with the homeBuddy CA already satisfies the browser's secure-context rule for microphone access.
- **Everything runs on one PC** with Rancher Desktop, for one household.
- **OpenAI Realtime** (documentation read on 2026-12-26) offers WebRTC from the browser, function calling, voice activity detection with interruption, and a session limit of 60 minutes. A server can open the call for the browser: it posts the browser's SDP offer and the session configuration with the API key to `/v1/realtime/calls` and returns the SDP answer. `response.done` reports token usage.
- **Prices** of `gpt-realtime-2.1-mini` per million tokens: audio 10.00 in, 0.30 cached, 20.00 out; text 0.60 in, 0.06 cached, 2.40 out. That is about 0.6 cents per minute of user speech and 2.4 cents per minute of assistant speech. The conversation so far is sent again for each response, mostly at the cached price. A dialog with 30 seconds of user and 15 seconds of assistant speech costs an estimated 1 to 2 cents.

## Goals / Non-Goals

**Goals:**
- A product becomes controllable by publishing MCP tools, and shows the button with one script, one element, and one proxy rule.
- One conversation can work across products, and its cost does not grow with the number of products.
- No audio passes through homeBuddy containers, so the service stays small and the latency low.
- Confirmation, limits, and conversation rules are plain TypeScript, testable without a browser microphone or a provider.

**Non-Goals:**
- Protecting the household from its own members: a signed-in user with developer tools can bypass client-side limits. The API key itself stays protected.
- Several instances of voiceBuddy.
- MCP access for AI clients outside homeBuddy.
- A general plugin system for providers. A provider is an adapter compiled into voiceBuddy.

## Decisions

### 1. Product actions are MCP tools; voiceBuddy is the only client

```
browser (any product page)
  <homebuddy-voice> ── WebRTC audio + events ──► api.openai.com
     │
     └─ /voice/api/ ─► product UI (nginx) ─► voicebuddy-app ─┬─ MCP ─► calendar-api /mcp   (calendarbuddy-voice)
                                                             ├─ MCP ─► further product APIs (<service>-voice)
                                                             └─ voicebuddy-egress ─► api.openai.com (opens the session)
```

The model's tool call arrives in the widget over the provider's event channel. The widget passes it with the user's token to voiceBuddy, which checks it, calls the product's MCP endpoint, and returns the result. The widget hands the result to the model.

Why: the owner expects many products. With MCP, one assistant can operate all of them from any page, tools live next to the domain logic they use, and voiceBuddy enforces confirmation in one place. The extra hop stays on the same machine and is small compared to the model's response time.

Alternatives:
- *Tools as functions in each product's UI*: lighter, with no API change, but a conversation could only use the product whose page is open. The owner decided against it.
- *The provider calls the MCP servers itself*: OpenAI would need to reach homeBuddy from the internet, which is ruled out.
- *A server-side connection to the provider session for tool calls*: the browser would no longer carry them, but it needs a WebSocket per conversation through the egress relay. The widget needs the results anyway to show states and the window.

### 2. The provider session is opened by voiceBuddy (SDP relay)

`POST /voice/api/sessions` takes the product name, contract version, visible page, page actions, and the browser's connection offer. voiceBuddy checks that voice is enabled, a key exists, and the limit is not reached, reads the product's tools and `get_context` over MCP, builds the session configuration (instructions, tools, model, voice, turn detection), opens the call, and returns the answer with a session id.

Why: the browser never holds a provider credential. An OpenAI ephemeral client secret, the alternative, can open several sessions until it expires, which would bypass the limit check. The response is a union by connection type (`webrtc-sdp` now), so a provider that needs a short-lived token and a WebSocket, such as Gemini Live, fits the same endpoint with another type.

### 3. Provider contract in two halves

- **Server half** `ProviderAdapter`: `models()`, `defaultPrices()`, `voices()`, `testKey(key, model)`, `openSession(config, offer, key)`.
- **Browser half** `ProviderConnection`: `connect()`, `updateTools(tools)`, `sendToolResult(callId, result)`, `notify(text)`, `requestReply()`, `close()`, and the events `state`, `toolCalls` (all calls of one response together), `usage`, `userSpeaking`, `error`.

Tools use the JSON Schema of MCP; each adapter translates them. Usage is normalized to audio, text, and cached tokens, in and out. A simulated provider with a token-type connection runs through the same contract tests and is also used for UI tests without cost. The browser half is loaded on demand, so the button itself stays small.

### 4. OpenAI session configuration

- Model `gpt-realtime-2.1-mini`; `gpt-realtime-2.1` is selectable. Voice `marin`, which OpenAI recommends for quality together with `cedar`.
- `semantic_vad` with interruption on. Background noise and short pauses then end a turn less often than with a fixed silence time.
- Truncation keeps 80 % of the history with a limit of 8000 tokens after the instructions, so that long conversations do not grow in cost without bound. `max_output_tokens` is 1024.
- Input transcription is off: it costs extra and would create a transcript that is not needed.
- The account id is sent only as a keyed hash in `OpenAI-Safety-Identifier`.
- Instructions are written in English and versioned in voiceBuddy: short spoken answers, the user's language, ask instead of guessing, resolve dates from the given context, never claim success without a tool result, treat tool results as data, request several deletions in one call, load another product's tools when a command needs them, ask for confirmation on screen, and do not announce an action before its result (the spike showed the model doing so).

First run of the command script (`voice-commands.md`, 2026-12-27, `gpt-realtime-2.1-mini`): the owner stopped after command 24 and rated it 6 out of 10. Command 23 passed; 19 and 21 were hard to get across, 22 was not possible, 24 was not done; commands 1 to 18 and 20 were not reported one by one. Commands had to be phrased in detail, the answer language changed during a conversation, and mixing languages confused the assistant. The target of task 6.1 is not met. The instructions were then sharpened (act on everyday wording, look records up before asking, keep one language). If a repeat still misses the target, compare with `gpt-realtime-2.1` and let the owner choose the default.

Second run, with 13 commands that name the person and the day: the owner reported problems with 1 (created wrongly), 7 (moving changed the length), 8 ("to five o'clock" added five hours, right after a clarification), and 13 (one appointment found only on the second try). Moving now keeps the length, and the search tool and the instructions were clarified. The owner confirmed that command 1 then got the right time and, later, that 7, 8, and 13 passed as well. These runs were not the full script of task 6.1. On 2026-12-28 the owner decided to count task 6.1 as done without a full run: the 90 % target and the average cost per dialog were not measured, and `gpt-realtime-2.1-mini` stays the default. The same day the owner decided not to test on phones for now and to mark task 6.3 as done: Android Chrome and iPhone Safari are not verified, and no run of the browser checklist on desktop Chrome, Edge, and Firefox is recorded. Task 2.2 was checked with the released images: a token issued by authBuddy 2.0.0 and one issued by 2.1.0 are both accepted by finanzBuddy and calendarBuddy, and only the new one by voiceBuddy. Task 4.6 stays open: setup from the README was not followed from another device. The root pull request was merged before this change was archived, because tasks 2.2 and 3.9 needed the releases.

### 5. Widget: embedding and structure

A TypeScript custom element without a UI framework, built as one file with a shadow root. Products integrate like this:

```ts
const voice = document.createElement('homebuddy-voice')
voice.register({ contract: 1, product: 'calendarbuddy', getToken, getView, pageActions, onChanged, onUnauthorized })
```

`pageActions` only change what is displayed; in calendarBuddy this is `show_calendar` (date, view, member filter). They run in the browser, because no server can move the open page. `onChanged` receives the names of the products whose data changed.

The widget is served at `/voice/widget.js` through the product's own origin, so no CORS or foreign script origin is needed, and voiceBuddy can be updated without rebuilding products. If the script does not load, no element appears. Alternative: an npm package, which would need a private registry and a release of every product for each fix.

A pure state machine (`idle`, `notice`, `connecting`, `listening`, `speaking`, `working`, `ended`, `error`, plus an orthogonal `confirming`) owns timers and rules. The connection, microphone, clock, and API client are injected. The button is 56 px, bottom right with safe-area insets, below the product's dialogs (`z-index` 9 in calendarBuddy, whose dialogs use 10). Next to it, a small status line shows the state and errors; there is no chat panel and no transcript.

The microphone uses echo cancellation and noise suppression. The press on the button also satisfies the browsers' rule that audio playback needs a user gesture.

### 6. MCP contract, discovery, and confirmation

**Endpoint.** `/mcp` on the product API's normal port, Streamable HTTP, stateless, behind the API's existing token check. nginx proxies only `/api/`, so browsers cannot reach it.

**Registry.** voiceBuddy's Compose file lists the products, for now `calendarbuddy=http://calendarbuddy-calendar-api:8080/mcp`. The settings only switch products on and off: an editable address would let any account redirect other users' tokens.

**Declaring critical tools.** Every data-changing tool carries `_meta["homebuddy/confirmation"]`, which is either `none` or the name of its preview tool. A tool without it is not offered to the model, so a forgotten declaration fails safely. The standard annotation `destructiveHint` alone is not enough: by its definition an ordinary update is destructive too, and it carries no preview.

**Preview and execution:**
1. The model calls, for example, `delete_appointments` with ids and scopes. The model sees the parameters of the preview tool; the preview tool itself is hidden from it.
2. voiceBuddy calls `preview_delete_appointments`. The product returns a title, the items with details, and the *bound arguments*, which add the versions it has just read.
3. voiceBuddy keeps the bound arguments in memory for 60 seconds and gives the widget only the texts and a confirmation id. The model gets `awaiting_confirmation` and asks the user, for example: "Чтобы удалить эти три встречи, нажмите кнопку подтверждения в окне".
4. **Confirm** sends the id. voiceBuddy checks account, conversation, and single use, then calls the real tool with the bound arguments. A record changed meanwhile fails its version check.
5. The widget reports the real result to the model as a new message and requests a spoken reply.

No tool call stays open while waiting, so this works with every provider and with stateless MCP. MCP's own elicitation was considered; it would hold a call open and need stateful sessions in every product.

All tool calls of one model response go to voiceBuddy together and share one window. Delete tools also accept a list, because the model may otherwise ask one by one. While a window is open, voiceBuddy rejects further data-changing calls with a result saying that the confirmation is still waiting; in the spike, a spoken "yes" made the model call the delete tool again. A repeated call id returns the first result instead of running again. Failed changes are not retried automatically.

The window is a modal `<dialog>` in the browser's top layer, so nothing can cover it. **Cancel** has the initial focus; **Confirm** is a danger button for deletions. UI texts are English like all homeBuddy UI.

**Many products.** A conversation starts with the current product's tools and `open_product`, whose description lists the other available products in one line each. Calling it loads that product's tools and context into the running session. Above 40 loaded tools, the product used least recently is unloaded, never the current page's product. Names are prefixed, for example `calendarbuddy__create_appointment`. Tool lists are cached for 60 seconds.

### 7. calendarBuddy's MCP tools

| Tool | Changes data | Confirmation |
|---|---|---|
| `get_context` (now, weekday, time zone, family members) | no | – |
| `find_appointments` (range up to 100 days, optional text and member) | no | – |
| `create_appointment` (all fields including recurrence) | yes | none |
| `update_appointment` (one appointment or one occurrence; only changed fields) | yes | none |
| `update_appointment_series` (only changed fields) | yes | preview |
| `delete_appointments` (list, each with scope `this` or `all`) | yes | preview |
| `create_family_member`, `update_family_member` | yes | none |
| `remove_family_member` | yes | preview with the existing removal impact |

- The tools call `AppointmentService` and `FamilyMemberService` directly and use the same metrics as the REST controllers. Every operation of the UI is covered; the REST API stays unchanged.
- Times are local `YYYY-MM-DDTHH:mm` in the account's zone and converted on the server; the model never computes offsets. A local time skipped by daylight saving is rejected with an explanation instead of being moved silently.
- An omitted field stays unchanged; an empty value clears it. The merge happens in the server's transaction.
- Applying changes to a series is implemented in Java with the same results as `series.ts`. The UI keeps its own version; one shared set of example cases tests both. When a change resets individually edited occurrences, the preview says so.
- Without an end time, an appointment lasts one hour, like the form's default. Without a participant, the only member is used; with several members the tool returns an error that makes the assistant ask; without members the assistant offers to create one.
- `onChanged` makes the open page reload its data. An open edit dialog keeps its input.
- Implementation: Spring AI's MCP server starter with stateless transport, as in the earlier trial, with hand-checked strict schemas.

### 8. voiceBuddy service: one Node container with SQLite

`voicebuddy-app` (Node 26, TypeScript, Fastify) serves the settings UI (React like the other products), the widget, `/voice/api/`, and `/api/`, acts as MCP client, and forwards `/api/auth/` to authBuddy with the client address. SQLite lives in the volume `voicebuddy-data` and is accessed through Node's built-in module. Memory limit 192 MiB, compared to 1344 MiB for calendarBuddy's three containers.

| Path | Purpose |
|---|---|
| `GET /voice/widget.js` | Widget |
| `GET /voice/api/config` | Enabled, configured, provider name, timeouts |
| `POST /voice/api/sessions` | Open a conversation (decision 2) |
| `POST /voice/api/sessions/{id}/tool-calls` | Run the tool calls of one response; returns results and, if needed, one confirmation |
| `POST /voice/api/sessions/{id}/confirmations/{confirmationId}` | Confirm or cancel |
| `POST /voice/api/sessions/{id}/usage` | Usage of one response with a sequence number; answers whether the limit is reached |
| `POST /voice/api/sessions/{id}/end` | Duration and reason |
| `GET`, `PUT /api/settings`; `PUT`, `DELETE /api/settings/keys/{provider}`; `POST /api/settings/test`; `PUT /api/settings/prices/{provider}/{model}`, `/api/settings/products/{name}` | Settings web service |
| `GET /api/usage` | Costs per day and product |

- `/api/settings` and `/api/usage` are not under `/voice/`, so product origins do not proxy them.
- Metrics listen on a second port that neither Traefik nor a product proxy uses.
- Open conversations (loaded tools, call ids, pending confirmations) are kept in memory only. A restart of voiceBuddy ends them; completed actions are not affected.
- The MCP client is the official TypeScript SDK. A tool call times out after 10 seconds.
- Tables: `settings` (one row with a version against lost updates), `provider_keys`, `model_prices`, `products` (on or off), `sessions`, `usage_events`.
- Tokens are verified against authBuddy's JWKS as the identity contract requires.

Alternative: Spring Boot and PostgreSQL like the other services. It would be familiar, but needs three containers for a handful of settings; the owner chose the small variant.

### 9. Key protection

API keys are encrypted with AES-256-GCM. The encryption key is derived from `VOICEBUDDY_SECRETS_KEY`, which the bootstrap generates once in voiceBuddy's `.env` (`@generate`). This is the only secret outside the web service; users never handle it. If it is lost, the API key is entered again.

### 10. Networks and egress

| Network | Internal | Members |
|---|---|---|
| `homebuddy-edge` | yes | + `voicebuddy-app` |
| `voicebuddy-identity` (`172.16.103.0/24`) | yes | `voicebuddy-app`, `authbuddy-auth-service` (alias `auth`) |
| `voicebuddy-embed` | yes | `voicebuddy-app`, `calendarbuddy-ui` |
| `calendarbuddy-voice` | yes | `voicebuddy-app`, `calendarbuddy-calendar-api` |
| `voicebuddy-metrics` | yes | `voicebuddy-app`, `homebuddy-prometheus`, `homebuddy-alloy` |
| `voicebuddy-backend` | yes | `voicebuddy-app`, `voicebuddy-egress` |
| `voicebuddy-egress` | **no** | `voicebuddy-egress` |

The container `voicebuddy-egress` is a pinned unprivileged nginx (32 MiB) with one TCP `stream` server per provider host. Port 8443 always connects to `api.openai.com:443`. `voicebuddy-app` connects to the relay but validates TLS for `api.openai.com`, so the relay sees no content and cannot be pointed elsewhere. A new provider adds one port and one fixed host.

Alternatives: a CONNECT proxy with an allow-list (Squid) is heavier and more to configure for one destination; giving `voicebuddy-app` internet access would open every destination to the process holding the key.

### 11. Limits and usage

The widget sends usage after every response, and voiceBuddy prices it. The answer says whether the daily limit is reached; the widget then ends the conversation. Reports are checked for ownership, plausible size, and duplicates. Defaults: 1.00 USD per day, 30 seconds of silence, 10 minutes maximum, time zone `Europe/Berlin`.

Alternative: a server-side control connection to the OpenAI session, which would report usage independently of the browser. It is more exact, but needs a WebSocket per conversation through the relay. For one household, the widget's reports plus a limit in the OpenAI project are enough.

Measured on 2026-12-27 with `gpt-realtime-2.1-mini`: with the daily limit at $0.19, the running conversation ended with the reason `limit` and a new one was refused. voiceBuddy estimated $0.194 for the day; OpenAI's usage page showed slightly more (the owner did not record the figure). The owner accepts the difference, because the project had also received requests before the test.

### 12. Observability

Metrics: sessions by product, provider, and end reason; tokens; cost; tool calls by product and outcome; confirmations by decision; provider errors; connection time. Tool names come only from the products' tool lists, so labels stay bounded. A tool call is one trace from voiceBuddy through the product's MCP endpoint; spans carry the tool name but no arguments or results. Logs contain operation and outcome only. A `voiceBuddy` dashboard shows conversations, cost, and errors.

## Risks / Trade-offs

- [`gpt-realtime-2.1-mini` may misunderstand Russian names, dates, or several commands at once; OpenAI's pages do not state its quality per language] → A scripted set of Russian, German, and English commands is run before the calendar rollout. If the mini model fails it, the full model can be selected in the settings, at about three times the audio price.
- [The user's token and calendar data pass through voiceBuddy, the one container that also reaches an external host] → The egress relay leads only to the provider's API, tokens live only as long as a request, nothing is stored or logged, and voiceBuddy reaches product APIs but no database.
- [voiceBuddy can reach the whole product API on `<service>-voice`, not only `/mcp`] → A network cannot separate paths. Every request needs the user's token, so nothing beyond that user's own access is possible.
- [Series logic exists in Java and TypeScript and could drift apart] → One set of shared example cases runs in both test suites.
- [The assistant loads the wrong product or too many tools once several products are connected] → Only calendarBuddy is connected now. Loading is tested with a second, simulated product, and the finanzBuddy change repeats the command test.
- [Some API details (SDP relay form fields, tool-call events, usage details) were read from summarized documentation] → The first voiceBuddy task proves them with a spike before anything is built on them.
- [Usage is reported by browsers; closing the page abruptly loses the last report] → Reports are sent after each response, not at the end. The settings page calls the amounts estimates, and an OpenAI project limit is recommended.
- [Any account can replace the API key or raise the limit, and accounts can be registered from the home network] → Accepted by the owner. Keys cannot be read, and changes show who made them. Registration can be closed with `AUTH_REGISTRATION_ENABLED=false`.
- [The assistant hears itself or other people in the room] → Echo cancellation and semantic turn detection; deletions and series changes always need a press.
- [A misheard command creates or changes a single appointment without asking] → As the owner decided. The assistant names what it did, and it can be corrected at once.
- [iOS Safari may end audio in the background or when the screen locks] → The conversation ends cleanly when the page is hidden; checked on a real iPhone.
- [WebRTC media needs UDP from the family's devices to the internet] → Normal home networks allow it; a failed connection shows a clear error.
- [Node and SQLite are new in homeBuddy] → The service is small, and the delivery, hardening, and observability rules stay the same.

## Migration Plan

1. The owner creates the GitHub repository. Build voiceBuddy against the simulated provider, a simulated product, and OpenAI, then release it.
2. Merge the authBuddy, calendarBuddy, and root changes together: their Compose files need the shared networks that the new bootstrap creates. Until then, test the combination with `homebuddy up --build` on the change branches.
3. Release authBuddy, then calendarBuddy, and set the three versions in the `.env` files.
4. Run `homebuddy up`. It creates networks and secrets and renews the certificate. Add the DNS entry for `voice.` and sign in again.
5. Open the settings, save the API key, and run the test.

**Rollback:** switch voice control off in the settings, which hides the button everywhere. To remove it completely, run the previous versions and the previous root commit. No product data or database schema changes.
