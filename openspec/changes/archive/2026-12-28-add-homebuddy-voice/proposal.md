# Proposal

## Why

Using homeBuddy means opening the right page and filling in forms, even for "dentist tomorrow at 15:15". The family wants to press one button, talk, and have it done. Two earlier attempts did not deliver this: the text pipeline with browser speech did not work the way the owner wants, and ChatGPT Dot could not be integrated. A realtime voice model from the "mini" class now makes a natural conversation affordable, at an estimated 1 to 2 US cents per short dialog.

## What Changes

- **New service voiceBuddy** (new repository `voiceBuddy/`), one small Node.js container with a SQLite file. It provides:
  - the **voice framework**: an embeddable web component with a floating button, the conversation, and the confirmation window;
  - the **settings web service** at `voice.<HOMEBUDDY_DOMAIN>`: API key, provider, model, voice, language, limits, prices, and usage;
  - a small session API that opens a conversation with the provider without ever giving the API key to the browser, and runs the assistant's actions as an MCP client.
- **Voice conversation.** Pressing the floating button starts a live speech-to-speech conversation. The user can interrupt, and the assistant answers in the language spoken. It ends on a second press, on request, after silence, or at the time limit.
- **Replaceable providers.** Provider-specific code sits behind one provider contract, and the provider is chosen in the settings. This change implements **OpenAI Realtime** (`gpt-realtime-2.1-mini` by default, because the owner already has an API key). Gemini Live is the intended second provider in a later change.
- **Products publish their actions as MCP tools.** Each product API serves an MCP endpoint with its tools. voiceBuddy discovers them at runtime and calls them with the signed-in user's own token. voiceBuddy knows nothing about calendars, and a new tool or product needs no voiceBuddy release.
- **One assistant for all products.** A conversation started in one product can use every connected product. Tools of other products are loaded only when needed, so many products do not make every conversation slower or more expensive.
- **Confirmation window instead of a spoken question.** Creating something and changing a single item run immediately. Deleting anything, changing a whole series, and removing a family member open a window listing exactly what will happen, described by the product itself. The assistant asks the user to confirm on screen, and only pressing **Confirm** runs the actions. A spoken "yes" does not.
- **calendarBuddy is the first product.** Its API gets an MCP endpoint covering every function of its UI: find, create, change, and delete appointments, including recurring ones; and manage family members. The assistant can also move the open calendar to a date or view. finanzBuddy is unchanged.
- **Spending control.** Usage is recorded per conversation and priced from editable prices. A daily limit blocks new conversations and ends running ones.
- **Platform contracts.** New host, networks, and certificate names; one new outbound path limited to `api.openai.com:443`; microphone permission for calendarBuddy's host only; voiceBuddy joins identity, logging, monitoring, tracing, and delivery.

## Capabilities

### New Capabilities

- `homebuddy-voice`: The voice contract between voiceBuddy and the products: embedding, conversation behavior, MCP tools, work across products, confirmation window, provider independence, central settings, spending limit, and privacy.

### Modified Capabilities

- `homebuddy-identity-contract`: Allows voiceBuddy, and only voiceBuddy, to relay the user's token to a product's MCP endpoint during a conversation.
- `homebuddy-edge`: Adds the `voice.` hosts, extends the server certificate to eight names, and allows the microphone on calendarBuddy's hosts.
- `homebuddy-deployment`: Adds voiceBuddy's networks, including one `<service>-voice` network per connected product API, and describes a service that serves its UI and API from one container.
- `homebuddy-container-hardening`: Adds voiceBuddy's egress relay as the only outbound path besides Traefik's ingress network, limited to the provider's host.
- `homebuddy-logging`: Collects `voicebuddy-` containers and adds the label value `voicebuddy`.
- `homebuddy-monitoring`: Adds `voicebuddy-metrics` and the `voicebuddy` service label.
- `homebuddy-tracing`: Adds the `voicebuddy` service namespace.
- `homebuddy-ui-family`: Adds voiceBuddy's palette, plum `#8A3A7B`.

voiceBuddy gets the audience `voicebuddy` through the procedure that `homebuddy-identity-contract` already defines for new services.

## Coordinated per-service changes

The per-service changes are created in their repositories as the first task of this change; the links resolve from then on.

| Order | Repository | Change | Delivers |
|---|---|---|---|
| 1 | voiceBuddy (new) | [`add-voice-buddy`](../../../../voiceBuddy/openspec/changes/archive/2026-12-28-add-voice-buddy/proposal.md) | Widget, provider contract with the OpenAI adapter, settings web service, session API, egress relay, Compose file, CI, releases |
| 2 | authBuddy | [`add-voice-audience`](../../../../authBuddy/openspec/changes/archive/2026-12-28-add-voice-audience/proposal.md) | Audience `voicebuddy` in issued tokens; membership in `voicebuddy-identity` as `auth` |
| 2 | root | this change | Manifest, Compose include, bootstrap networks and certificate, Traefik, hardening check, monitoring, documentation |
| 3 | calendarBuddy | [`add-calendar-voice-control`](../../../../calendarBuddy/openspec/changes/archive/2026-12-28-add-calendar-voice-control/proposal.md) | MCP endpoint and calendar tools in `calendar-api`, embedded button, `/voice/` proxy, refresh after changes |

finanzBuddy is not affected.

**Rollout order:** voiceBuddy is built and released first, because nothing depends on it yet. The authBuddy, calendarBuddy, and root changes are then merged together, because their Compose files use shared networks that only the new root bootstrap creates. authBuddy is released before calendarBuddy, so that tokens carry the new audience when the button appears; users sign in again once. Until an API key is saved, the button explains that voice control is not set up, and every product works as before.

## Non-goals

- Gemini or any other second provider (the contract is built and tested for it, the adapter is not).
- MCP tools and voice control in finanzBuddy; it is the intended next product.
- Access to the MCP endpoints for AI clients outside homeBuddy, such as desktop assistants. The endpoints stay internal.
- Wake word, always-on listening, or conversations that continue with the page closed.
- A text chat.
- Roles or per-account settings: any signed-in account may change the settings, as the owner decided.
- Storing audio or transcripts.

## Impact

- **Root:** `repos.txt`, `.gitignore`, `README.md`, `AGENTS.md`, `CLAUDE.md`, `docs/ARCHITECTURE.md`, `docker-compose.yml`, `docker-compose.build.yml`, `scripts/homebuddy.sh` and `.ps1` with their tests, `scripts/ci/check-hardening.sh`, `traefik/dynamic/`, `monitoring/`.
- **authBuddy:** default audiences, Compose networks, tests, documentation.
- **calendarBuddy:** MCP endpoint, tools, and tests in `calendar-api`; the button in the UI and `nginx.conf`; Compose networks. The REST API and database schema are unchanged.
- **voiceBuddy:** everything. The owner creates the GitHub repository `RtCryo/voiceBuddy`.
- **Operator:** an OpenAI API key with billing, a DNS entry for `voice.<HOMEBUDDY_DOMAIN>` on LAN devices, and one more `homebuddy up`, which renews the server certificate with the same CA. A spending limit in the OpenAI project is recommended as a second barrier.
- **Privacy:** during a conversation, the microphone audio and the data the assistant looks up (appointment titles, times, places, notes, family member names) go to OpenAI, directly from the browser. Tool calls and their results also pass through voiceBuddy, which keeps them in memory only. Nothing is sent before the button is pressed.
