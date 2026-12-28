# Design

## Context

This change only adapts the shared contract. How voiceBuddy implements it, and the alternatives, are in the design of [`add-claude-provider`](../../../voiceBuddy/openspec/changes/archive/2026-12-28-add-claude-provider/design.md).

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
