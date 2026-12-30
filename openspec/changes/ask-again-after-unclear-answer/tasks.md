# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service change.

## 1. voiceBuddy: `ask-again-after-unclear-answer`

- [ ] 1.1 Verify that voiceBuddy's [`ask-again-after-unclear-answer`](../../../voiceBuddy/openspec/changes/archive/2026-12-30-ask-again-after-unclear-answer/tasks.md) is implemented, that its `ci` check passes, and that its release has published the images.

## 2. Root workspace

- [x] 2.1 Describe the behavior in the voice sections of `README.md` and `docs/ARCHITECTURE.md`. Verify that they match the released version.

## 3. Verification in the installation

- [ ] 3.1 Repeat the conversations that failed, in the composed mode: a lone "Нет", "Nein", and "Stopp" in the last two seconds, and the assistant's question in the microphone while nobody speaks. Verify that none of them stores an appointment without a yes or a press.
- [ ] 3.2 Verify that silence still stores the appointment after 15 seconds, and that a spoken yes and a correction still work.
- [ ] 3.3 With the owner, try the window on the tablet at the usual volume. Verify that silence does not lead to the question more often than the owner accepts.

## 4. Completion

- [ ] 4.1 Archive this change, then open the pull request. Verify that `openspec validate --all --strict` passes.
