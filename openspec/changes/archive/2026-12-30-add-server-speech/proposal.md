# Proposal

## Why

With Claude, each device's browser recognizes the speech and speaks the answers. On the owner's main device, an old tablet, this is not usable: the recognition is interrupted every few seconds, and the voice is not acceptable. The computer that runs homeBuddy can do both, free and at home.

## What Changes

- **Two ways to talk, without a choice of engines:** OpenAI does everything itself, as before; or Claude, with Parakeet for hearing and Pokka for speaking.
- voiceBuddy gets a speech service in the homeBuddy stack for both. Devices only record and play.
- **The rule about audio changes.** Until now no audio passes through homeBuddy containers. With Claude, the user's audio and the answers now do, in memory only, and never leave homeBuddy.
- **BREAKING: the recognition and the voices of the browser and the recognition on the device are removed.** Claude's voice and its temperature stay settings.
- voiceBuddy's backend network gets a third member, the speech service.
- If the service fails, the element says so. There is no fallback.
- Traefik no longer collects requests and answers on the routes that carry sound, so the first sound is heard at once. There the product's proxy and voiceBuddy limit the size of a request instead of Traefik.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-voice`: homeBuddy hears and speaks itself in the composed mode; which audio may pass through its containers.
- `homebuddy-deployment`: the speech service on `voicebuddy-backend`.
- `homebuddy-edge`: who limits the size of a request on the routes that carry sound.

## Impact

- **voiceBuddy:** the whole implementation, in [`add-server-speech`](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-add-server-speech/proposal.md).
- **calendarBuddy, authBuddy, finanzBuddy:** no change. The embedding contract stays at version 1; ports and addresses stay the same.
- **Host:** up to six processor threads while someone talks, about 1.1 GiB more memory, and an image of about 1 GB.
- **Root:** two routes of Traefik, the speech service in `docker-compose.build.yml`, the networks, containers, edge, and voice section of `docs/ARCHITECTURE.md`, and `README.md`.
- **Rollout order:** this contract, the voiceBuddy release, verification in the central stack, and the root documentation.
- **Coordination:** `add-single-sign-on` changes the same requirements about networks in `homebuddy-deployment` and about limits in `homebuddy-edge`, and neighboring lines of Traefik's routes, and `review-voice-appointments` changes other requirements of `homebuddy-voice`. The change that is archived later takes over the text of the earlier one first.
