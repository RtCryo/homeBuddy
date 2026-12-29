# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service changes.

## 1. voiceBuddy: `add-voice-button-offsets`

- [x] 1.1 Verify that [`add-voice-button-offsets`](../../../../voiceBuddy/openspec/changes/archive/2026-12-28-add-voice-button-offsets/tasks.md) is implemented, that its `ci` check passes, and that its release has published the image

## 2. calendarBuddy: `redesign-calendar-ui`

- [x] 2.1 Verify that [`redesign-calendar-ui`](../../../../calendarBuddy/openspec/changes/archive/2026-12-28-redesign-calendar-ui/tasks.md) is implemented against that release, that its `ci` check passes, and that its release has published the images

## 3. Root workspace

- [x] 3.1 Add the placement of the button to "Voice control" and the browser's connection to Open-Meteo to the topology in `docs/ARCHITECTURE.md`; verify that both match the released versions and that no container gained an outbound connection

## 4. Verification of the whole system

- [x] 4.1 With the owner's consent to use Docker, verify in calendarBuddy at 1440, 1024, 768, and 375 px that the button floats at the lower right, that no empty strip remains, and that every control can be moved out from under it

## 5. Completion

- [x] 5.1 Archive both per-service changes, then this one, update the links to their archived paths, and open the pull requests afterwards; verify that `openspec validate --all --strict` passes in all three repositories
