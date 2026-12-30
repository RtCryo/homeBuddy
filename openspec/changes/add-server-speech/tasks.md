# Tasks

Root tasks only coordinate and verify. The implementation is in [voiceBuddy's tasks](../../../voiceBuddy/openspec/changes/archive/2026-12-30-add-server-speech/tasks.md).

## 1. Contract

- [x] 1.1 Compare the contract, whose rule about audio the owner accepted on 2026-12-30, with `add-single-sign-on` and `review-voice-appointments`. Verify with `openspec validate add-server-speech --strict`.

- [x] 1.2 Exempt the routes that carry sound from Traefik's `buffering`, and add `voicebuddy-speech` to `docker-compose.build.yml`. Verify with requests that the headers, the address rule, and the limits for requests remain, that oversized bodies are refused on these routes with and without `Content-Length`, that other routes keep their body limit, and that the first sound of a sample arrives before the sample is complete.

## 2. voiceBuddy

- [ ] 2.1 Track voiceBuddy's change `add-server-speech` until it is archived and released. Verify that both released images exist.

- [x] 2.2 Before that release, have voiceBuddy limit a piece of sound to 8 kB (design.md, Risks). Verify that pieces of the largest size leave no temporary file in `calendarbuddy-ui`.

## 3. Verification in the central stack

Docker runs and conversations with the real Claude need the owner's consent.

- [ ] 3.1 Update voiceBuddy and `VOICEBUDDY_VERSION`. Verify that all containers are healthy, that the hardening check passes for `voicebuddy-speech`, and that conversations with OpenAI work as before.
- [ ] 3.2 Verify that `voicebuddy-speech` reaches no public address and that Traefik, the product UIs, and the product APIs cannot reach it.
- [ ] 3.3 With Claude, talk on the computer and the tablet at the same time. Verify that both are understood and hear the answers without gaps, that `calendarbuddy-ui` stays within its memory limit, and that the products stay responsive.
- [ ] 3.4 Search logs, metrics, traces, and voiceBuddy's database for words of the conversation, and the containers' file systems for sound, also in the proxy of `calendarbuddy-ui`. Verify that nothing is found.
- [ ] 3.5 Return to the previous release and forward again. Verify that conversations work in both releases and that the previous one finds the former recognition and voices.

## 4. Documentation

- [ ] 4.1 Update containers, networks, images, and the voice section of `docs/ARCHITECTURE.md`, and `README.md`. Verify that all links resolve.
- [ ] 4.2 Archive this change, then open the pull request.
