# Design

## Context

This change adapts the shared contract. How voiceBuddy implements it, and the alternatives, are in the design of [`add-composed-voice-mode`](../../../../voiceBuddy/openspec/changes/archive/2026-12-29-add-composed-voice-mode/design.md).

## Goals / Non-Goals

**Goals:** make the two kinds of conversation visible, make the steps of the composed one exchangeable, and allow recognition without audio leaving the device.

**Non-Goals:** speech models in homeBuddy containers, cloud services for recognition or speech, another assistant than Claude in the composed mode, settings per device, changes to products.

## Decisions

- **Two modes instead of three free choices.** OpenAI Realtime cannot be split into steps, so offering it as "recognition" or "voice" would promise combinations that do not exist.
- **Running actions is not a step to configure.** Products run their own tools. Making this exchangeable would weaken the confirmation rule.
- **Recognition on the device means in the browser.** Audio stays out of homeBuddy containers, as decided in [`add-claude-voice-provider`](../2026-12-28-add-claude-voice-provider/design.md).
- **Failure instead of fallback.** The browser's recognition may send audio to its manufacturer. A user who chose recognition on the device must not get this without a decision, so the element stops with a message.
- **Settings stay installation-wide.** A device that is too weak for recognition on the device therefore cannot use voice control until the setting is changed for everyone. A choice per device would be a change of its own.

## Risks / Trade-offs

- [TinyASR was published in December 2026 and changes daily] → voiceBuddy pins one version and starts with a trial after which the owner decides. The modes are useful without it.
- [One device cannot run the model] → Clear message; the browser's recognition stays available as a setting.
