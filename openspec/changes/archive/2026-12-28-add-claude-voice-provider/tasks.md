# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service change.

## 1. voiceBuddy: `add-claude-provider`

- [x] 1.1 Verify that the trial in [`add-claude-provider`](../../../../voiceBuddy/openspec/changes/archive/2026-12-28-add-claude-provider/tasks.md) is recorded and that the owner decided to continue. Otherwise withdraw this change.
- [x] 1.2 Verify that the voiceBuddy change is implemented, that its `ci` check passes, and that its release has published the image.

## 2. Root workspace

- [x] 2.1 Update `docs/ARCHITECTURE.md` (service table, topology, voice control, egress) for Claude and `api.anthropic.com`. Verify that it matches `docker compose config`.
- [x] 2.2 Extend "Voice control" in `README.md`: subscription token and personal use, supported browsers, language, and which company receives audio, text, and looked-up data. Verify each statement against the released version.

## 3. Verification of the whole system

- [x] 3.1 Verify that both providers work in calendarBuddy without a change to calendarBuddy, and that switching applies to the next conversation without a restart.
- [x] 3.2 Verify that `voicebuddy-app` reaches both provider hosts only through the relay and no other external host, and that `scripts/ci/check-hardening.sh` passes unchanged. (The hardening check runs in the `ci` check of the root pull request, which has to pass before the merge.)
- [x] 3.3 Verify privacy after a Claude conversation: its words, appointment titles, member names, tokens, and the Claude token are not found in logs, traces, metrics, or voiceBuddy's database.

## 4. Completion

- [x] 4.1 Archive the voiceBuddy change, then this one, and open the pull requests afterwards. Verify that `openspec validate --all --strict` passes in both repositories.
