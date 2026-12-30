# Proposal

## Why

Conversations in the installation showed that a short refusal such as "Нет" or "Stopp" can be recognized as nothing or as other words. The countdown of a review then started again and stored the appointment against the user's will. Once the assistant's own voice in the microphone confirmed one.

## What Changes

- Once anything is noticed from the user while a review is open, time no longer stores the record. It waits for a spoken agreement, **Confirm**, or **Cancel**.
- When what was noticed could not be understood, the assistant asks once whether to save.
- In the composed mode the model can confirm a review only when the user's words clearly agree.
- When nobody says anything, 15 seconds of silence store the record as before. Critical actions do not change.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-voice`: what ends the countdown of a review, the question after an unclear answer, and what counts as agreement.

## Impact

- **voiceBuddy:** [`ask-again-after-unclear-answer`](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-ask-again-after-unclear-answer/proposal.md), released as 3.1.0; 3.1.1 corrects the echo filter.
- **calendarBuddy, finanzBuddy, authBuddy:** no change. The declaration of a review and the embedding contract stay the same, so voiceBuddy can be released and rolled back to 3.0.0 alone.
- **Root:** the voice section of `README.md` and `docs/ARCHITECTURE.md`.
