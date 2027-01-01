# Proposal

## Why

The family wants to use homeBuddy in German. calendarBuddy gets a language setting, and the Android app, which shows calendarBuddy's pages, has screens of its own that must follow it.

## What Changes

- calendarBuddy offers English and German and marks its pages with the chosen language.
- The Android app shows its own screens in the language the calendar was last shown in, English before that. One setting switches both.
- The workspace rule that all UI copy is English allows the languages a service's design system names besides English.

## Capabilities

### Modified Capabilities

- `homebuddy-android`: the language of the app's own screens, and what a product provides for it.

## Impact

Per-service changes:

- [calendarBuddy `add-german-language`](../../../../calendarBuddy/openspec/changes/archive/2027-01-01-add-german-language/proposal.md)
- [androidBuddy `add-german-language`](../../../../androidBuddy/openspec/changes/archive/2027-01-01-add-german-language/proposal.md)

Rollout: calendarBuddy first, then the app. Either order works: an older calendar marks its pages as English, so a newer app stays English; an older app ignores the mark.

Not affected: authBuddy, voiceBuddy, and finanzBuddy.
