# Design

## Context

See [proposal.md](proposal.md). `homebuddy-ui-family` fixes the shell for all products, and calendarBuddy's design-system reference is its model. The design of the calendar itself is in calendarBuddy's change [`fit-calendar-to-tablet`](../../../../calendarBuddy/openspec/changes/archive/2026-12-31-fit-calendar-to-tablet/design.md).

## Goals / Non-Goals

**Goals:** allow the menu button without making the other products change.

**Non-Goals:** the menu button in other products, or a change of the shell in wider windows.

## Decisions

### 1. An option in the contract instead of a deviation in calendarBuddy

calendarBuddy's reference is the model for the others, so it cannot deviate from itself. *Alternative:* requiring the menu button everywhere would be more uniform, but would need changes and releases in finanzBuddy and voiceBuddy that nobody asked for. They can adopt the option later.

### 2. The menu holds the whole sidebar and is always closed at first

On the board the calendar needs the whole window, and navigation is rarely used. The menu shows the sidebar that people know, so nothing new has to be learned or designed per product. *Alternative:* a sidebar collapsed to icons, which the owner declined because it still takes 72 px.

## Risks / Trade-offs

- **Products differ on a small window until the others follow** → accepted; destinations and names are the same in both forms.
- **Two open root changes describe the board** → a task aligns the wording before the second one is archived.
