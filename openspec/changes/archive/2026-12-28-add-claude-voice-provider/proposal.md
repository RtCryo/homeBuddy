# Proposal

## Why

The owner wants to use Claude, with their own Claude subscription instead of an API key, as a second provider for voice control. The contract `homebuddy-voice` names OpenAI as the only provider and assumes that the provider itself hears and speaks. Claude's API works with text, so the owner chose the browser's speech functions for listening and speaking. `homebuddy-container-hardening` allows outbound connections to OpenAI only.

## What Changes

- **Claude becomes the second provider** beside OpenAI. OpenAI stays the default.
- **A provider may rely on the browser's speech functions.** An automatic language then means the browser's language, and a browser without speech recognition gets a clear message.
- **Privacy rules cover text.** Audio still never passes through a homeBuddy container. The text of a Claude conversation passes through voiceBuddy, in memory only. The browser may send the audio to its manufacturer, and the first-use notice says so.
- **Personal use.** The subscription is the owner's, and the server is personal to the owner. Anthropic's terms do not allow it on behalf of other people.
- **Usage** comes from the provider's response when voiceBuddy calls the model itself.
- **Egress:** `api.anthropic.com:443` becomes the second fixed destination of voiceBuddy's relay.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-voice`: Second provider, browser speech, privacy of conversation text, and source of usage numbers.
- `homebuddy-container-hardening`: Second fixed destination of the egress relay.

## Impact

- **voiceBuddy:** implemented by [`add-claude-provider`](../../../../voiceBuddy/openspec/changes/archive/2026-12-28-add-claude-provider/proposal.md), which started with a trial and a decision by the owner.
- **authBuddy, calendarBuddy, finanzBuddy:** no change. Networks, ports on the host, and the embedding contract stay the same.
- **Root:** `docs/ARCHITECTURE.md` and the voice section of `README.md`.
- **Rollout order:** agree on this contract, release voiceBuddy, set its new version in the installation, then merge the root documentation.
