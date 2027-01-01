# Tasks

Root tasks coordinate and verify. The calendar is implemented and tested in calendarBuddy's change. Work on a new branch `improve-calendar-on-tablet` from the updated `main`.

## 1. calendarBuddy: `fit-calendar-to-tablet`

- [x] 1.1 Verify that `refresh-open-calendar` is merged before the work starts, and that the design-system reference describes the menu button as this contract does.
- [x] 1.2 Verify the released version on the tablet, in the app and in both orientations: the month fits, a day opens and closes with Back and a press outside, the idle screen appears after the pause and leaves with a press, and no sidebar or strip is shown after a restart, while the menu button leads to the settings and sign-out.
- [ ] 1.3 Verify by voice on the tablet, in both modes: a conversation started from the idle screen, one that opens a day, and one with a confirmation window. Each can be seen and stopped at any time.
- [x] 1.4 Verify that finanzBuddy's and voiceBuddy's references need no recorded deviation, because the menu button is an option.

## 2. After the first use

- [x] 2.1 voiceBuddy `enliven-voice-button`: verify that it is released before calendarBuddy, and that a product that sets none of the new properties gets the button as before.
- [ ] 2.2 calendarBuddy `show-month-and-messages`: verify the released version on the tablet: months of five and six weeks fit, a swipe moves the month, the messages lead to the settings, and the time and weather do not appear during a conversation longer than the pause.
- [x] 2.3 androidBuddy `keep-app-in-landscape`: verify on the tablet that the released app stays in landscape.

## 3. Completion

- [x] 3.1 Align the "On the charger" and "Power cut" scenarios of `homebuddy-android` with the idle screen, in `add-homebuddy-android` if it is still open and otherwise in this change. Verify that both changes validate and do not contradict each other.
- [ ] 3.2 Archive the services' changes, then this one, and open the pull request. Verify that `openspec validate --all --strict` passes.
