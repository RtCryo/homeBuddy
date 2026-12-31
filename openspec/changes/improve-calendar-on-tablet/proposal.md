# Proposal

## Why

On the family's tablet the calendar does not fit into the window, because the sidebar and less important controls take its room. The calendar's part is solved in calendarBuddy, but the shared contract requires every page to show a sidebar or a strip.

## What Changes

- In windows of 1200 px or less, a product may show neither sidebar nor strip and open the sidebar from a menu button instead. It is an option: products that keep the present behavior need no change.
- calendarBuddy uses it and fits its calendar to the tablet, with the day in a sheet and the time and weather as an idle screen.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-ui-family`: a menu button in place of sidebar and strip in smaller windows.
- `homebuddy-android`: the board scenarios allow for the time and weather of an unused calendar.

## Coordinated per-service changes

| Order | Repository | Change | Delivers |
|---|---|---|---|
| 1 | calendarBuddy | [`refresh-open-calendar`](../../../calendarBuddy/openspec/changes/refresh-open-calendar/proposal.md) | Already in progress; changes the same files |
| 2 | calendarBuddy | [`fit-calendar-to-tablet`](../../../calendarBuddy/openspec/changes/fit-calendar-to-tablet/proposal.md) | Layout, menu button, sheet, and idle screen |
| 3 | root | this change | The contract and the check on the tablet |

**Rollout order:** as in the table. calendarBuddy can be released and rolled back alone.

## Impact

- **androidBuddy:** no change; the app shows the new pages after a reload. Its Back control works with the sheet and the menu, because each is a step in the page's history.
- **voiceBuddy:** no change; calendarBuddy moves the voice button with the existing properties.
- **authBuddy, finanzBuddy:** no change.
- **`homebuddy-android`:** its change is archived, so this change aligns the wording of its board scenarios.
