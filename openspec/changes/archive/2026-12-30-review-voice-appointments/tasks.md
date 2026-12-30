# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service changes.

## 1. voiceBuddy: `add-review-confirmation`

- [x] 1.1 Verify that [`add-review-confirmation`](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-add-review-confirmation/tasks.md) is implemented, that its `ci` check passes, and that its release has published the image. It starts after voiceBuddy's [`add-server-speech`](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-add-server-speech/tasks.md) is merged, because it builds on the new recognition.
  - Verified on 2026-12-30: voiceBuddy pull request #16 merged with a green `ci` check, released as 2.1.0; the stack runs 3.0.0. The trial on the tablet (its task 2.7) is still open.

## 2. calendarBuddy: `review-voice-appointments`

- [x] 2.1 Verify that [`review-voice-appointments`](../../../../calendarBuddy/openspec/changes/archive/2026-12-30-review-voice-appointments/tasks.md) is implemented, that its `ci` check passes, and that it is released after voiceBuddy. It starts after calendarBuddy's [`add-general-appointments`](../../../../calendarBuddy/openspec/changes/archive/2026-12-30-add-general-appointments/tasks.md) is archived, because the window shows an appointment without participants as "General".
  - Verified on 2026-12-30: calendarBuddy pull request #69 merged with a green `ci` check, released as 2.5.0 after voiceBuddy 2.1.0; the stack runs 3.0.0.

## 3. Root workspace

- [x] 3.1 Describe both kinds of confirmation in the voice section of `docs/ARCHITECTURE.md`. Verify that it matches the released versions.
  - Done, together with a user explanation in the voice section of `README.md`.

## 4. Verification of the whole system

- [ ] 4.1 With the owner's consent (local stack, paid provider), create appointments in Russian and German in the all-in-one and the composed mode. Verify each way to decide: spoken yes, Confirm, 15 seconds of silence, spoken no, also in the last second, Cancel, and a spoken correction, and that the calendar holds exactly the confirmed appointments.
  - Partly done on 2026-12-30, composed mode only; results in design.md. Every way to decide worked in Russian and German, but a lone "нет" or "nein" in the last two seconds (two of five tries) and a lone "Stopp" (both German tries) were not understood, and time stored the appointment. Open: the all-in-one mode with OpenAI, which the owner has not allowed; German with a matching language setting; the owner's trial on the tablet.
- [x] 4.2 Verify in the same stack that a deletion still ignores a spoken yes and is discarded after 60 seconds.
  - Verified on 2026-12-30 in the composed mode: the spoken yes changed nothing, and the deletion was discarded after 60 seconds.
- [x] 4.3 Verify that the titles, notes, and names shown in the window are not found in logs, traces, metrics, or voiceBuddy's database.
  - Verified on 2026-12-30 for the composed mode, after the conversations of 4.1: no hit in the logs of all containers, Loki, Tempo, Prometheus, or a copy of voiceBuddy's database.

## 5. Completion

- [x] 5.1 Archive the two service changes, then this one, and open the pull requests afterwards. Verify that `openspec validate --all --strict` passes in the three repositories.
  - Verified on 2026-12-30: `openspec validate --all --strict` passes in the root, voiceBuddy, and calendarBuddy.
