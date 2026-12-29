# Proposal

## Why

The voice button reserves an 88 px strip at the end of every product page, so that it never hides the last row. calendarBuddy's redesign fills the window with the calendar and a day panel, and there the strip is only an empty gray zone, while the button could lie over the free end of the panel. The embedding contract offers no way to say so.

## What Changes

- A product may set the button's distances from the right and the bottom and the reserved room with three CSS custom properties. Without them nothing changes.
- A product that reduces the reserved room takes over keeping its controls clear of the button.
- The button stays in the lower right corner and floats.
- The root architecture documentation describes this and the browser's direct connection to Open-Meteo, which calendarBuddy's redesign adds for its weather display.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-voice`: placement of the button and who keeps content clear of it. The embedding contract stays at version 1.

## Impact

- **voiceBuddy:** [`add-voice-button-offsets`](../../../../voiceBuddy/openspec/changes/archive/2026-12-28-add-voice-button-offsets/proposal.md) implements the properties.
- **calendarBuddy:** [`redesign-calendar-ui`](../../../../calendarBuddy/openspec/changes/archive/2026-12-28-redesign-calendar-ui/proposal.md) uses them. This is one part of the redesign; the rest needs no coordination.
- **authBuddy, finanzBuddy:** no change. Networks, routes, ports, and outbound connections of containers stay the same.
- **Rollout order:** voiceBuddy, then calendarBuddy, then the root documentation. The wrong order does no harm: an older voiceBuddy ignores the properties and keeps the strip.
