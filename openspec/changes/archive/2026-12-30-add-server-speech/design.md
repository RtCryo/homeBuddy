# Design

## Context

See proposal.md for the motivation. The technical design and the measurements are in the [voiceBuddy change](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-add-server-speech/design.md). This document holds only what concerns the services together.

## Goals / Non-Goals

**Goals:** a contract that lets homeBuddy hear and speak for every device, without a change to any product.

**Non-Goals:** rules for a particular engine, a third mode, a fallback, a shared speech service for other purposes.

## Decisions

- **The user's audio may pass through containers, under strict limits.** Decided by the owner on 2026-12-30. Until now it stayed outside, but with the browser's recognition it could go to the browser's manufacturer. Now it stays at home: in memory, during a conversation, and only in the product's proxy, voiceBuddy, and the speech service.
- **The speech service belongs to voiceBuddy.** It is a component like the egress relay: only `voicebuddy-app` reaches it, over `voicebuddy-backend`. That network is internal; the only way out on it is the egress relay, which reaches nothing but the two AI providers, and the service has no key for them. No new network is needed.
- **Sound uses the product's existing `/voice/` proxy.** The microphone's sound travels as short requests, about seven per second, and the answers as a stream that is not collected. The limit at the edge is 100 requests per second for each address. No product's proxy needs another route or more memory.
- **Traefik does not limit bodies where sound passes.** Its only limit for bodies, the middleware `buffering`, also collects every answer and has no setting for requests alone. Two routes therefore do without it: `/voice/` on the hosts of a product that embeds voice control, and `POST /api/settings/speech-sample` on the voice hosts, the only sound of the settings page. All other rules of the edge stay. The limit moves to the next hop: the product's nginx refuses more than 1 MiB, and voiceBuddy allows 1 MiB for a turn of the conversation, 8 kB for a piece of sound, and 256 KiB elsewhere. Both also count bodies without a stated length. Exempting the whole voice host was rejected, because its other routes gain nothing. Every product that embeds voice control needs such a route in Traefik. Traefik counts its limits for each route, so these two routes have budgets of their own, apart from the rest of their host.
- **A failure is told, not replaced**, for hearing and speaking alike.

## Risks / Trade-offs

- [A product's proxy writes sound to a temporary file] → nginx keeps a body in memory up to its buffer, 8 KiB on x86-64. voiceBuddy therefore limits a piece to 8,000 bytes: the widget's usual pieces are about 5 kB, and after a delay it sends several of at most 7,680 bytes in a row, so no file is made. Should a proxy ever write one, that file of `calendarbuddy-ui` is in its `/tmp`, which is memory (`tmpfs`, as the hardening baseline gives every container with a read-only root), so no sound reaches a disk.
- [A product embeds voice control and its proxy has no body limit] → The contract demands one, nginx has 1 MiB by default, and voiceBuddy's own limits hold in any case.
- [The proxy holds back or collects the answers] → The response switches buffering off; verified on `calendarbuddy-ui` with its 64 MiB limit.
- [Several devices behind one address reach the edge's limit] → Two conversations need about 15 requests per second.
- [Speech slows other services on the same host] → A processor limit for the container; verified while finanzBuddy and calendarBuddy are used.
- [A lone "Стоп" over the loudspeaker is sometimes missed] → A second try stops the assistant, and the button always ends the conversation.

## Migration Plan

Update voiceBuddy's checkout and `VOICEBUDDY_VERSION` together. Conversations with Claude use the speech service from then on, after a new agreement on each device. Rollback: return both to the previous release; it finds the former recognition and voices.

## Verification of the edge

Taken on 2026-12-30 in the local stack, with the rules of this change and voiceBuddy built from its branch.

| What | Result |
|---|---|
| Sample of a voice (6 s of sound), first sound through Traefik, 6 times | 0.15 to 0.21 s; 0.11 to 0.25 s directly from voiceBuddy |
| Sentence of a conversation (7 s), first sound through Traefik and `calendarbuddy-ui`, 6 times | 0.16 to 0.27 s; 0.90 to 0.98 s over a route that still collects |
| 2 MiB on every route of voiceBuddy under `/voice/` of a calendar host, with length, chunked, and over HTTP/2 without length | 413 from `calendarbuddy-ui` |
| 256 KiB and one byte on the same routes, and on the sample | 413 from voiceBuddy, except for a turn, whose limit is 1 MiB, and requests whose body nobody reads (`GET`) |
| One byte above its limit on every route of voiceBuddy, directly, with length and chunked | 413, except `GET`, which does not read a body |
| 20 MiB chunked on the sample, 10 times | refused each time: 413, once 502 because the connection closed while the body was still sent |
| Other routes of the voice hosts, and other methods on the sample's path, 2 MiB | 413 from Traefik |
| Headers, address rule, limits for requests and concurrent requests on the two routes | unchanged: headers present, 403 from a public address, 429 above the limits |
| `/api/auth/login` | 429 after 11 quick requests, as before |
| Temporary files of `calendarbuddy-ui`, 20 pieces of each size | none up to 8000 bytes; with 15 and 16 kB, 11 to 12 of 20 with a stated length and all 20 chunked |
| Answer with 54 s of sound, read 20 s late | no temporary file |
| 84 pieces of the largest size (7,680 bytes) back to back, as when the widget catches up, with a stated length and chunked | all accepted within 1 s, no temporary file; a control with 15,360 bytes wrote one for each of 20 pieces |


## Verification in the central stack

Taken on 2026-12-30 with the released voiceBuddy 2.0.0 on the homeBuddy computer (12 threads, 8 GB for Docker), which was also in use for a game and for other containers.

**Real and simulated.** The owner tried the release candidate on the tablet over Wi-Fi with the real Claude and reported that everything works; the session records show one conversation of 134 s. Everything else ran on the computer: headless Chrome instead of devices, recorded sentences (made by speech synthesis) instead of a person, a loudspeaker fed back quietly into the microphone, test accounts, and the real Claude. Claude only answered questions about an empty calendar.

| What | Result |
|---|---|
| Containers of the released versions, with finanzBuddy and monitoring | healthy, as far as they have a healthcheck |
| `scripts/ci/check-hardening.sh`, with authBuddy at its release 2.1.0 | 23 containers pass |
| `voicebuddy-speech`, to the outside: addresses, names, routes | no route, no name resolution, only its backend network |
| Traefik, the UIs and APIs of calendarBuddy and finanzBuddy, authBuddy, to `voicebuddy-speech` | name does not resolve, address unreachable; `voicebuddy-app` reaches it |
| Two conversations at once, computer at 100 % load from other programs and the whole stack | both understood; answers with gaps of 0.1 to 3.4 s; one conversation ended as too slow |
| Two more, under similar load, without finanzBuddy and monitoring | both ended as too slow while still recognizing |
| Two more, with less other load | both understood and answered; one gap of 0.16 s |
| `calendarbuddy-ui` during these | at most 19 of 64 MiB, no restart, no temporary file |
| Response times during the last two, 95th percentile | calendar UI 0.11 s, calendar API 0.18 s, voice UI 0.08 s; before, without conversations: 0.15, 0.94, 0.20 s |
| Words of the conversations in logs, metrics, traces, voiceBuddy's database, and the containers' output | none |
| Files with sound or words in `voicebuddy-app`, `voicebuddy-speech`, `calendarbuddy-ui`, Traefik, the relay | none |
| Back to 1.4.0 on a copy of the data, after settings were saved with 2.0.0, and forward again | conversations with Claude work in both; 1.4.0 finds its recognition, voices, and settings |
