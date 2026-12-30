# Proposal

## Why

An appointment created by voice is stored at once. A misheard time, name, or date is noticed only later in the calendar, if at all. The owner wants to see the complete appointment before it is stored, without having to press anything when it is right.

## What Changes

- Before an appointment is created by voice, a window shows it in detail: title, date and time, participants, repetition, location, and notes.
- The window closes and the appointment is stored when the user **says** that it is right or presses **Confirm**.
- After **15 seconds without an answer**, the appointment is stored, the window closes, and the assistant says that it was saved. The seconds are visible and count only while nobody speaks and the assistant is not working.
- **Cancel**, Escape, or a spoken "no" stores nothing. A spoken correction shows the corrected appointment in the window instead.
- The contract gets a second kind of confirmation for this, the **review**. Any product may declare it for tools that add something and are easy to undo.
- Deletions, changes of a whole series, and removals of members stay as they are: they run only after a press, and time never confirms them.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-voice`: the review as a second kind of confirmation, beside critical actions.

## Impact

- **voiceBuddy:** window, spoken confirmation, countdown, and the server's rules, in [`add-review-confirmation`](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-add-review-confirmation/proposal.md).
- **calendarBuddy:** preview and declaration for `create_appointment`, in [`review-voice-appointments`](../../../../calendarBuddy/openspec/changes/archive/2026-12-30-review-voice-appointments/proposal.md).
- **authBuddy, finanzBuddy:** no change. The embedding contract stays at version 1; networks, ports, and settings stay the same.
- **Root:** the voice section of `docs/ARCHITECTURE.md`.
- **Rollout order:** agree on this contract, release voiceBuddy, then calendarBuddy, whose part follows its [`add-general-appointments`](../../../../calendarBuddy/openspec/changes/archive/2026-12-30-add-general-appointments/proposal.md), verify, and merge the root documentation.
- **Not included:** changes of a single appointment and new family members still run without a window.
