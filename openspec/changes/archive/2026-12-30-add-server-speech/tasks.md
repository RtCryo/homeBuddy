# Tasks

Root tasks only coordinate and verify. The implementation is in [voiceBuddy's tasks](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-add-server-speech/tasks.md).

## 1. Contract

- [x] 1.1 Compare the contract, whose rule about audio the owner accepted on 2026-12-30, with `add-single-sign-on` and `review-voice-appointments`. Verify with `openspec validate add-server-speech --strict`.

- [x] 1.2 Exempt the routes that carry sound from Traefik's `buffering`, and add `voicebuddy-speech` to `docker-compose.build.yml`. Verify with requests that the headers, the address rule, and the limits for requests remain, that oversized bodies are refused on these routes with and without `Content-Length`, that other routes keep their body limit, and that the first sound of a sample arrives before the sample is complete.

## 2. voiceBuddy

- [x] 2.1 Track voiceBuddy's change `add-server-speech` until it is archived and released. Verify that both released images exist.

  voiceBuddy 2.0.0. `voicebuddy-app:2.0.0` and `voicebuddy-speech:2.0.0` were pulled without a login.

- [x] 2.2 Before that release, have voiceBuddy limit a piece of sound to 8 kB (design.md, Risks). Verify that pieces of the largest size leave no temporary file in `calendarbuddy-ui`.

## 3. Verification in the central stack

Docker runs and conversations with the real Claude need the owner's consent.

- [ ] 3.1 Update voiceBuddy and `VOICEBUDDY_VERSION`. Verify that all containers are healthy, that the hardening check passes for `voicebuddy-speech`, and that conversations with OpenAI work as before.

  Open: no conversation with OpenAI was held, because its API is billed and no key is stored. The containers and the hardening check are verified (design.md, Verification in the central stack).
- [x] 3.2 Verify that `voicebuddy-speech` reaches no public address and that Traefik, the product UIs, and the product APIs cannot reach it.

  No direct route to any address outside; through voiceBuddy's egress relay, on the same network, the two provider hosts can be reached, as design.md decides.
- [ ] 3.3 With Claude, talk on the computer and the tablet at the same time. Verify that both are understood and hear the answers without gaps, that `calendarbuddy-ui` stays within its memory limit, and that the products stay responsive.

  Open: no conversation ran on the tablet and the computer at the same time. The owner held one conversation on the tablet alone, and two ran at once on the computer with recorded sentences. Memory and response times were as required, but under load from other programs the answers had gaps or the conversations ended as too slow (design.md, Verification in the central stack).
- [x] 3.4 Search logs, metrics, traces, and voiceBuddy's database for words of the conversation, and the containers' file systems for sound, also in the proxy of `calendarbuddy-ui`. Verify that nothing is found.

  Nothing was found.
- [x] 3.5 Return to the previous release and forward again. Verify that conversations work in both releases and that the previous one finds the former recognition and voices.

  On a copy of the data volume, with stand-ins for the browser's recognition and voices. How they sound and hear on a device, and TinyASR, were not tried.

## 4. Documentation

- [x] 4.1 Update containers, networks, images, and the voice section of `docs/ARCHITECTURE.md`, and `README.md`. Verify that all links resolve.
- [x] 4.2 Archive this change, then open the pull request.
