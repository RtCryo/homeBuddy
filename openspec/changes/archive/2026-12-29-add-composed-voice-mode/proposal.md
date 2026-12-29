# Proposal

## Why

The settings offer one choice, the provider, although two different kinds of conversation hide behind it: OpenAI does everything in one model, while with Claude listening, understanding, and speaking are separate steps. The owner wants to see these two modes and to configure the steps of the second one, above all to recognize speech on the device instead of with the browser's service, which may send audio to its manufacturer.

## What Changes

- **Two voice modes.** *All in one* uses the OpenAI API for listening, understanding, and speaking. *Composed* has a separate setting for speech recognition, for the assistant, and for the spoken answer. OpenAI in the all-in-one mode stays the default.
- **Speech recognition in the composed mode** is either the browser's own or **TinyASR**, an open-source model that runs in the browser. With TinyASR no audio leaves the device.
- **The assistant** in the composed mode is Claude, and **the spoken answer** comes from the voices of the browser, both as today. Further choices can be added without another change of the contract's structure.
- **No silent change of recipient.** When the selected recognition does not work on a device, the element says so and does not use another one.
- **Privacy notice per combination.** It names who receives the audio, the text, and the answers, and appears again when the recipients change.
- Running actions is not configurable: products run them through their tools, with the same confirmation in both modes.
- Existing installations keep their provider, model, voices, and keys.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-voice`: Two modes, the steps of the composed mode, recognition on the device, the list of settings, and the privacy notice.

## Impact

- **voiceBuddy:** implemented by [`add-composed-voice-mode`](../../../../voiceBuddy/openspec/changes/archive/2026-12-29-add-composed-voice-mode/proposal.md), which starts with a trial of TinyASR.
- **authBuddy, calendarBuddy, finanzBuddy:** no change. The embedding contract stays at version 1; networks, ports, and egress stay the same.
- **Root:** `docs/ARCHITECTURE.md` and the voice section of `README.md`.
- **Rollout order:** agree on this contract, release voiceBuddy, set its new version in the installation, verify, then merge the root documentation.
