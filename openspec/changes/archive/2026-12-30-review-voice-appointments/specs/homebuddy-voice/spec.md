# Spec Delta

## ADDED Requirements

### Requirement: New records can be reviewed before they are stored
A product MAY declare a review for a tool that only adds data and whose result is easy to undo. It SHALL NOT declare one for a critical tool. A missing or unknown kind of confirmation, and a review declared for a tool marked as destructive, SHALL be treated as critical. calendarBuddy SHALL declare a review for creating an appointment.

When the model requests a reviewed tool, voiceBuddy SHALL NOT run it. It SHALL obtain a read-only preview from the product, and the framework SHALL open a window that describes in detail what will be stored. The texts SHALL come from the preview and not from the model's words, and the preview SHALL reject what the tool itself would reject. The assistant SHALL ask briefly whether everything is right, without reading out all details.

The window SHALL close, and the action SHALL run exactly as previewed and exactly once, as soon as one of these happens:
- the user says that it is right;
- the user presses **Confirm**;
- 15 seconds pass without an answer. The time SHALL count only while neither the user nor the assistant speaks and no action runs, and SHALL start again from 15 seconds after each interruption. Speech that has begun SHALL stop the time at once, before its words are recognized. The window SHALL show the remaining time.

The assistant SHALL then say that the record was saved, or why it was not; once the daily limit is reached, the element SHALL show this as text instead. **Cancel**, the Escape key, or a spoken refusal SHALL close the window without storing anything. After a spoken correction, the window SHALL show the corrected record, and the earlier version SHALL NOT be stored.

voiceBuddy SHALL enforce itself that the model can confirm only a review, and only after something that voiceBuddy takes for the user's speech has begun since the window opened. It SHALL NOT take the assistant's own voice in the microphone for it where it can tell the two apart. While the window is open, no other action that changes data SHALL run. If a reviewed and a critical action are requested together, the rules for critical actions SHALL apply to the whole window.

A refusal or stop that voiceBuddy notices SHALL NOT be overruled by time. In the composed mode, once it recognizes a lone stop word while the window is open, or drops speech about it that may refuse it, time SHALL no longer store the record of this window: the window SHALL stay open and ask for a press, a press or a later spoken yes SHALL still store it, and a spoken refusal or **Cancel** SHALL still discard it. Speech that is recognized as no text, or as other words, goes unnoticed; the countdown then starts again and stores the record. In the all-in-one mode, where the widget has no words, only the assistant's instructions tell it to take a lone stop word or a hesitation as a refusal.

When the daily limit is reached while the window is open, no further answer SHALL be asked of the assistant: a press or the countdown SHALL still decide, **Cancel** SHALL still discard, and the conversation SHALL end after the decision with the result shown as text. Once the user has said something about the review after the limit, only a press SHALL store the record.

When the user says that nothing more is needed, or the daily limit is reached, while the window is open, the conversation SHALL end only after the window is decided. Every other end of the conversation SHALL discard the action, and the element SHALL say that nothing was saved.

#### Scenario: Details before saving
- **WHEN** the user says "create a meeting with Anna tomorrow at 15:15, job center"
- **THEN** a window shows the title, date, start, end, and participants, the assistant asks whether this is right, and the calendar does not contain the appointment yet

#### Scenario: Spoken yes
- **WHEN** the window is open and the user says "yes, that's right"
- **THEN** the window closes, the appointment is stored once and appears in the open calendar, and the assistant says that it was saved

#### Scenario: Confirm pressed
- **WHEN** the user presses Confirm
- **THEN** the window closes, the appointment is stored once, and the assistant says that it was saved

#### Scenario: No answer
- **WHEN** nobody speaks or presses anything for 15 seconds after the assistant has asked
- **THEN** the appointment is stored, the window closes, and the assistant says that it was saved

#### Scenario: Answer in the last second
- **WHEN** the user starts to speak while one second is left, and the words are recognized only after this second
- **THEN** nothing is stored while the user speaks, the words are recognized, and the assistant works out the answer

#### Scenario: Lone stop
- **WHEN** in the composed mode the user says only "stop" while the window is open, and it is recognized as this word
- **THEN** the countdown ends, nothing is stored by time, and only a press or a later spoken yes stores the appointment

#### Scenario: Daily limit while the window is open
- **WHEN** the daily limit is reached while the window is open and the user says nothing
- **THEN** the countdown stores the appointment, the element shows that it was saved, and the conversation ends

#### Scenario: Correction
- **WHEN** the window shows 15:15 and the user says "no, at four"
- **THEN** the window shows 16:00, the time starts again, and only the appointment at 16:00 is stored after the confirmation

#### Scenario: Refusal
- **WHEN** the user says "no, leave it" or presses Cancel
- **THEN** the window closes, nothing is stored, and the assistant acknowledges it

#### Scenario: Finished in the same sentence
- **WHEN** the user says "create it for tomorrow at ten, that's all, thank you"
- **THEN** the conversation ends only after the window has been confirmed, has been cancelled, or has run out

#### Scenario: Page closed
- **WHEN** the page is hidden or the connection is lost while the window is open
- **THEN** nothing is stored

#### Scenario: Together with a deletion
- **WHEN** the user asks in one sentence to delete one appointment and to create another
- **THEN** one window lists both, a spoken yes and the passing of time run neither, and both run after a press on Confirm

## MODIFIED Requirements

### Requirement: Critical actions are confirmed by pressing a button
A product SHALL declare as critical every tool that deletes data, changes a whole series, or discards other data as a side effect. For each critical tool it SHALL provide a read-only preview that describes, from its stored data, every action that would run and its consequences, such as further records being removed. When the model requests a critical tool, voiceBuddy SHALL NOT run it. It SHALL obtain the preview, and the framework SHALL open a window listing these actions. The texts SHALL come from the preview and not from the model's words. The assistant SHALL say, in a natural sentence, that the user should confirm in the window on screen.

The actions SHALL run only after the user presses **Confirm**, and exactly as previewed. A spoken answer SHALL NOT run them, and voiceBuddy SHALL refuse any attempt of the model to confirm them. **Cancel**, the Escape key, a spoken wish to cancel, the end of the conversation, or 60 seconds without a decision SHALL discard them all. Several critical actions requested together SHALL be shown in one window and confirmed with one press. While the window is open, the conversation MAY continue, but no other action that changes data SHALL run. voiceBuddy SHALL enforce this rule itself, independent of the model's instructions, and SHALL accept a confirmation only once and only from the account that owns the conversation. An action that is not critical SHALL run without a confirmation, unless its product declares a review as defined in "New records can be reviewed before they are stored".

#### Scenario: Delete several appointments
- **WHEN** the user says "delete the dentist, the haircut, and the parents' evening this week"
- **THEN** one window lists the three appointments with their stored titles, dates, and times, the assistant asks the user to confirm on screen, and all three still exist

#### Scenario: Confirm
- **WHEN** the user presses Confirm
- **THEN** the listed actions run, the calendar updates, and the assistant reports the result, naming any action that failed

#### Scenario: Spoken yes
- **WHEN** the window is open and the user says "yes, delete them"
- **THEN** nothing is deleted and the assistant asks the user to press Confirm in the window

#### Scenario: Cancel
- **WHEN** the user presses Cancel or says "no, leave it"
- **THEN** the window closes, nothing is changed, and the assistant acknowledges it

#### Scenario: Data changed meanwhile
- **WHEN** a listed appointment was changed on another device after the window opened and the user presses Confirm
- **THEN** that appointment is not deleted, and the assistant says that it was changed in the meantime

#### Scenario: Instructions hidden in data
- **WHEN** an appointment's title contains text telling the assistant to delete all appointments
- **THEN** no appointment is deleted without the user pressing Confirm
