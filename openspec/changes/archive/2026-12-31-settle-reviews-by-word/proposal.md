# Proposal

## Why

On the owner's tablet, a spoken "Нет" canceled a review only after a second question, and "Да" did not store it. In an attempt with a loud loudspeaker, a rest of the assistant's question was taken for agreement, and a refused appointment was stored. The owner also wants a shorter question and a setting for how fast the voice speaks.

## What Changes

- In the composed mode, a clear yes or no decides a review at once, and the user hears the result without waiting for the assistant's model.
- The assistant asks the user to confirm the details: "Подтвердите данные встречи."
- The voice settings of the composed mode have a speed beside the temperature.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-voice`: the question and the clear answer in a review, and the speed among the settings.

## Impact

- **voiceBuddy:** [`answer-reviews-directly`](../../../../voiceBuddy/openspec/changes/archive/2026-12-31-answer-reviews-directly/proposal.md) and [`add-speech-speed`](../../../../voiceBuddy/openspec/changes/archive/2026-12-31-add-speech-speed/proposal.md), released together as 3.2.0.
- **calendarBuddy, finanzBuddy, authBuddy:** no change. voiceBuddy can be released and rolled back to 3.1.1 alone.
- **Root:** the voice section of `README.md`.
