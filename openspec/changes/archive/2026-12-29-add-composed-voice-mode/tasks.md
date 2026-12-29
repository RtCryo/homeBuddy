# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service change.

## 1. voiceBuddy: `add-composed-voice-mode`

- [x] 1.1 Verify that the trial in [`add-composed-voice-mode`](../../../../voiceBuddy/openspec/changes/archive/2026-12-29-add-composed-voice-mode/tasks.md) is recorded with the owner's decision. If the owner decides against TinyASR, remove it from both changes before the implementation continues.
- [x] 1.2 Verify that the voiceBuddy change is implemented, that its `ci` check passes, and that its release has published the image.

## 2. Root workspace

- [x] 2.1 Update `docs/ARCHITECTURE.md` (service table, voice control) for the two modes and recognition on the device. Verify that it matches the released version and `docker compose config`.
- [x] 2.2 Rewrite the comparison, setup, browser, language, and privacy parts of "Voice control" in `README.md` for the two modes. Verify each statement against the released version.

## 3. Verification of the whole system

- [ ] 3.1 Verify in the local stack that both modes work in calendarBuddy without a change to calendarBuddy, that switching applies to the next conversation without a restart, and that settings and keys from before the update are kept.
  - Partly verified with voiceBuddy 1.4.0 and its local build: the composed mode works in calendarBuddy with both recognitions, recognition changes apply without a restart, and settings and keys from before the update are kept. The all-in-one mode was not run by voice after the update.
- [ ] 3.2 Verify with the browser's network log that no audio is sent during a conversation with TinyASR, and that the model files come from the product's own origin.
  - Not verified with the browser's network log. During the owner's conversations with TinyASR voiceBuddy received text turns only, and the model files are served under the product's own `/voice/` path.
- [x] 3.3 Load the model files through calendarBuddy over a throttled connection and verify that `calendarbuddy-ui` stays below its memory limit and does not restart.
- [x] 3.4 Verify privacy after a conversation with TinyASR: its words, appointment titles, member names, and tokens are not found in logs, traces, metrics, or voiceBuddy's database.

## 4. Completion

- [x] 4.1 Archive the voiceBuddy change, then this one, and open the pull requests afterwards. Verify that `openspec validate --all --strict` passes in both repositories.
