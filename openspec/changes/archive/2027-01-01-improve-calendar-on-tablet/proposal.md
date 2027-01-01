# Proposal

## Why

On the family's tablet the calendar does not fit into the window, because the sidebar and less important controls take its room. The calendar's part is solved in calendarBuddy, but the shared contract requires every page to show a sidebar or a strip.

## What Changes

- In windows of 1200 px or less, a product may show neither sidebar nor strip and open the sidebar from a menu button instead. It is an option: products that keep the present behavior need no change.
- calendarBuddy uses it and fits its calendar to the tablet, with the day in a sheet and the time and weather as an idle screen.
- After the family had used it: the month view shows one whole month, hints wait behind a bell, and the bar holds icons with a larger voice button in its middle.
- A conversation with the voice assistant counts as use of the calendar, so the time and weather do not appear while someone speaks.
- A product may set the size, colors, and placement of the voice button, which shows by motion whether it listens or speaks.
- The Android app stays in landscape.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-ui-family`: a menu button in place of sidebar and strip in smaller windows.
- `homebuddy-android`: the board scenarios allow for the time and weather of an unused calendar, and the app stays in landscape.
- `homebuddy-voice`: more properties for the voice button, and the product learns when a conversation begins and ends.

## Coordinated per-service changes

| Order | Repository | Change | Delivers |
|---|---|---|---|
| 1 | calendarBuddy | [`refresh-open-calendar`](../../../../calendarBuddy/openspec/changes/archive/2026-12-31-refresh-open-calendar/proposal.md) | Open pages stay current |
| 2 | calendarBuddy | [`fit-calendar-to-tablet`](../../../../calendarBuddy/openspec/changes/archive/2026-12-31-fit-calendar-to-tablet/proposal.md) | Layout, menu button, sheet, and idle screen |
| 3 | voiceBuddy | [`enliven-voice-button`](../../../../voiceBuddy/openspec/changes/archive/2027-01-01-enliven-voice-button/proposal.md) | Motion, size, and placement of the button; settings of the voice at Conversation |
| 4 | calendarBuddy | [`show-month-and-messages`](../../../../calendarBuddy/openspec/changes/archive/2027-01-01-show-month-and-messages/proposal.md) | Whole month, messages, and the new bar |
| 5 | androidBuddy | [`keep-app-in-landscape`](../../../../androidBuddy/openspec/changes/archive/2027-01-01-keep-app-in-landscape/proposal.md) | Landscape only |
| 6 | root | this change | The contract and the check on the tablet |

**Rollout order:** as in the table. Step 4 uses the new properties of the voice button, so voiceBuddy is released before calendarBuddy and not rolled back alone. androidBuddy is independent of both.

## Impact

- **androidBuddy:** the app shows the new pages after a reload and needs a new installation only for landscape. Its Back control works with the sheet and the menu, because each is a step in the page's history.
- **voiceBuddy:** new optional properties; the version of the embedding contract stays.
- **authBuddy, finanzBuddy:** no change.
- **`homebuddy-android`:** its change is archived, so this change aligns the wording of its board scenarios.
