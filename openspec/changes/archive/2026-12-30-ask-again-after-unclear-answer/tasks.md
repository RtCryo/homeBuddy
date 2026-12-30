# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service change.

## 1. voiceBuddy: `ask-again-after-unclear-answer`

- [x] 1.1 Verify that voiceBuddy's [`ask-again-after-unclear-answer`](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-ask-again-after-unclear-answer/tasks.md) is implemented, that its `ci` check passes, and that its release has published the images. Released as 3.1.0, with a fix for the echo filter in 3.1.1 (voiceBuddy pull requests 22 to 25).

## 2. Root workspace

- [x] 2.1 Describe the behavior in the voice sections of `README.md` and `docs/ARCHITECTURE.md`. Verify that they match the released version.

## 3. Verification in the installation

- [x] 3.1 Repeat the conversations that failed, in the composed mode: a lone "Нет", "Nein", and "Stopp" in the last two seconds, and the assistant's question in the microphone while nobody speaks. Verify that none of them stores an appointment without a yes or a press. Verified on 2026-12-30 with a test account, synthetic speech, and Claude Haiku: "Stopp" twice and "Нет" twice in the last two seconds, "Nein" twice in the middle of the time. All six canceled the appointment. A question that came back as "Wow, ist richtig so" stored nothing. "Nein" in the last two seconds was not reached again.
- [x] 3.2 Verify that silence still stores the appointment after 15 seconds, and that a spoken yes and a correction still work. Verified on 2026-12-30: with 3.1.1, three of three silent reviews were stored after 15 seconds, although the question came back garbled in one. With 3.1.0, two of two garbled questions had made the window wait for a press. A spoken yes stored, and a correction opened a new window that a yes stored.
- [ ] 3.3 With the owner, try the window on the tablet at the usual volume. Verify that silence does not lead to the question more often than the owner accepts. Open: this needs the owner and the tablet.

## 4. Completion

- [x] 4.1 Archive this change, then open the pull request. Verify that `openspec validate --all --strict` passes.
