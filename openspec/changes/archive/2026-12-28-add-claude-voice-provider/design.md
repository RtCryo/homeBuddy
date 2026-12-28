# Design

## Context

This change only adapts the shared contract. How voiceBuddy implements it, and the alternatives, are in the design of [`add-claude-provider`](../../../../voiceBuddy/openspec/changes/archive/2026-12-28-add-claude-provider/design.md).

## Goals / Non-Goals

**Goals:** allow Claude without weakening the rules for keys, confirmation, stored data, and egress.

**Non-Goals:** speech models in homeBuddy containers, a third speech service, changes to products.

## Decisions

- **The contract names who hears and speaks, not a technology.** A provider either has speech or relies on the browser. A later provider fits one of the two without another contract change, apart from its name and host.
- **Audio stays out of homeBuddy containers.** A local speech container was offered and not chosen; it would have needed this rule to change.
- **Conversation text may pass through voiceBuddy, in memory only.** The credential must stay on the server, so somebody on the server has to call Claude. voiceBuddy runs Claude Code for this, because only it can use a subscription.
- **The browser's manufacturer is named as a possible recipient.** homeBuddy cannot prevent this or always detect it, so the user is told before the first conversation.
- **Interruption by speaking stays required for every provider.** Browser speech may make it harder; the trial in voiceBuddy shows whether it works.

## Risks / Trade-offs

- [The earlier assistant with browser speech did not satisfy the owner] → voiceBuddy's change began with a trial, after which the owner decided to continue.
- [A second external host widens egress] → One fixed host on its own relay port, TLS verified inside voiceBuddy's container, same single-member network.

## Verification with voiceBuddy 1.1.0 (2026-12-28)

In the owner's local stack.

- **Release:** the `ci` check of the voiceBuddy pull request and of the release pull request passed, and the image `voicebuddy-app:1.1.0` is published.
- **Egress:** from `voicebuddy-app`, direct connections to a public address and to both provider hosts failed. Through the relay, `api.openai.com` on port 8443 and `api.anthropic.com` on port 8444 answered with a verified certificate. `example.com`, another site of the same delivery network, and a provider host on the other provider's port were refused.
- **Privacy:** logs of all five services and the traces and metrics of voiceBuddy from the last 24 hours, which include conversations with Claude, and voiceBuddy's database were searched for the appointment titles, notes, places, and member names of the calendar, for Cyrillic text (the conversations were in Russian), and for keys and tokens. Nothing was found. finanzBuddy's logs were searched in their newest 5000 lines only.
- **Both providers:** on the released version, without a restart, the owner spoke from calendarBuddy, unchanged, with Claude and, after switching the provider in the settings, with OpenAI, and reports having checked both. The records show a conversation with two answers from `claude-haiku-5-5` and one with five answers from `gpt-realtime-2.1-mini`. Two earlier conversations with Claude ended without an answer (page hidden, silence); the records do not say why.
- **Hardening:** `scripts/ci/check-hardening.sh` needs `jq`, which the owner's computer does not have; it runs in the `ci` check of the root pull request.
