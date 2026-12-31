# Spec Delta

## MODIFIED Requirements

### Requirement: Settings live in one web service
All voice settings SHALL be managed in the web service at `voice.<HOMEBUDDY_DOMAIN>` and SHALL apply to the whole installation. None of them SHALL need to be set in an `.env` file or in a product. Any signed-in homeBuddy account SHALL be able to read and change them. The settings SHALL be: voice control on or off; mode; for the all-in-one mode model and voice; for the composed mode the assistant with its model, and the voice of the answers per language with its temperature and speed; API key per provider; language (automatic or fixed); silence timeout; maximum conversation duration; daily spending limit; time zone of the limit; prices per model; and which registered products voice control may use. The page SHALL show for each registered product whether its tools are reachable. Addresses of products SHALL NOT be editable there, because the user's token is sent to them. Invalid values SHALL be rejected with a message at the field. A change SHALL apply to the next conversation. The page SHALL show when and by which account the settings were last changed.

An API key SHALL be stored encrypted with a key kept outside the settings database, SHALL never be returned by any API or sent to a browser (only whether it is set and its last four characters), and SHALL never be logged. The web service SHALL offer a test that reports whether the provider accepts the key and the selected model.

#### Scenario: Enter the key
- **WHEN** a signed-in user saves an API key and runs the test
- **THEN** the page reports whether the provider accepted it, and later shows only "set" and the last four characters

#### Scenario: Not set up yet
- **WHEN** no API key is stored and a user presses the voice button
- **THEN** the element says that voice control is not set up and links to the settings web service, and the microphone is not requested

#### Scenario: Voice control switched off
- **WHEN** voice control is switched off in the settings
- **THEN** products show no voice button after their next page load, and new conversations are refused

#### Scenario: Without a sign-in
- **WHEN** a client without a valid token for the audience `voicebuddy` calls any settings, session, or usage API
- **THEN** it receives 401 and no data

### Requirement: Two voice modes
The settings SHALL offer exactly two modes. In the **all-in-one** mode, OpenAI SHALL listen, understand, and speak in one model; this SHALL be the default. In the **composed** mode, shown as Claude, homeBuddy's speech service SHALL recognize the speech, Claude SHALL understand the user and word the answers, and the speech service SHALL speak them. Which engines recognize and speak SHALL NOT be a setting; the voice, its temperature, and its speed SHALL be. The speed SHALL NOT change the pitch. Each mode SHALL keep its own choices when the other is selected.

Running actions SHALL NOT be a setting: in both modes the products SHALL run them through their tools, with the same authorization and the same confirmation. An installation from before the modes SHALL keep its provider, model, voices, and keys: OpenAI SHALL become the all-in-one mode, and Claude the composed mode. A recognition or a voice of the browser that was selected before SHALL be replaced by the speech service.

#### Scenario: Composed conversation
- **WHEN** the composed mode is selected and the user asks for an appointment
- **THEN** the speech service turns the speech into text, Claude requests calendarBuddy's tool, calendarBuddy stores the appointment, and the speech service speaks the answer that Claude worded

#### Scenario: Switch and return
- **WHEN** a user changes from the composed to the all-in-one mode, saves, and later changes back
- **THEN** the assistant's model, the voices, the temperature, and the speed are those selected before

#### Scenario: Same confirmation
- **WHEN** the user asks in either mode to delete an appointment
- **THEN** nothing is deleted until the user presses Confirm

#### Scenario: Update of an installation
- **WHEN** an installation that uses Claude is updated to the version with modes
- **THEN** the next conversation uses the composed mode with the same model and token without a visit to the settings

### Requirement: New records can be reviewed before they are stored
A product MAY declare a review for a tool that only adds data and whose result is easy to undo. It SHALL NOT declare one for a critical tool. A missing or unknown kind of confirmation, and a review declared for a tool marked as destructive, SHALL be treated as critical. calendarBuddy SHALL declare a review for creating an appointment.

When the model requests a reviewed tool, voiceBuddy SHALL NOT run it. It SHALL obtain a read-only preview from the product, and the framework SHALL open a window that describes in detail what will be stored. The texts SHALL come from the preview and not from the model's words, and the preview SHALL reject what the tool itself would reject. The assistant SHALL ask the user briefly to confirm the details, without reading out all of them.

The window SHALL close, and the action SHALL run exactly as previewed and exactly once, as soon as one of these happens:
- the user says that it is right;
- the user presses **Confirm**;
- 15 seconds pass in which nothing is noticed from the user. The time SHALL count only while neither the user nor the assistant speaks and no action runs, and SHALL start again from 15 seconds after each interruption. Speech that has begun SHALL stop the time at once, before its words are recognized. The window SHALL show the remaining time.

The assistant SHALL then say that the record was saved, or why it was not; once the daily limit is reached, the element SHALL show this as text instead. **Cancel**, the Escape key, or a spoken refusal SHALL close the window without storing anything. After a spoken correction, the window SHALL show the corrected record, and the earlier version SHALL NOT be stored.

voiceBuddy SHALL enforce itself that the model can confirm only a review, and only after something that voiceBuddy takes for the user's speech has begun since the window opened. It SHALL NOT take the assistant's own voice in the microphone for it where it can tell the two apart. In the composed mode the words SHALL also clearly agree, with a word that the assistant has not just said. There, an answer that is nothing but a yes or nothing but a no SHALL decide at once, and the user SHALL hear the result without waiting for the assistant's model. While the window is open, no other action that changes data SHALL run. If a reviewed and a critical action are requested together, the rules for critical actions SHALL apply to the whole window.

Once voiceBuddy notices anything from the user while the window is open, time SHALL NOT store the record of this window: it waits for a spoken agreement or **Confirm**, and a spoken refusal or **Cancel** discards it. When what was noticed could not be understood, the assistant SHALL ask once for this window, briefly and in the language of the conversation, whether to save, except after the daily limit; a lone stop word is not asked about. A corrected record is a new window with its own time. Speech that is too quiet or too short to be noticed still goes unnoticed. In the all-in-one mode the widget has no words, so only the assistant asks, and only its instructions tell it what counts as agreement.

When the daily limit is reached while the window is open, no further answer SHALL be asked of the assistant: a press or the countdown SHALL still decide, **Cancel** SHALL still discard, and the conversation SHALL end after the decision with the result shown as text. Once anything is noticed from the user, only a press SHALL store the record after the limit.

When the user says that nothing more is needed, or the daily limit is reached, while the window is open, the conversation SHALL end only after the window is decided. Every other end of the conversation SHALL discard the action, and the element SHALL say that nothing was saved.

#### Scenario: Details before saving
- **WHEN** the user says "create a meeting with Anna tomorrow at 15:15, job center"
- **THEN** a window shows the title, date, start, end, and participants, the assistant asks to confirm the details, and the calendar does not contain the appointment yet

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
- **THEN** nothing is stored by time, and only a press or a later spoken yes stores the appointment, without a further question

#### Scenario: Answer not understood
- **WHEN** the user says a short word while the window is open, and it is recognized as nothing
- **THEN** nothing is stored by time, and the assistant asks once whether to save

#### Scenario: No answer to the question
- **WHEN** the assistant has asked whether to save and nobody answers
- **THEN** the window stays open and does not store the appointment, and the assistant does not ask again

#### Scenario: Assistant hears itself
- **WHEN** in the composed mode the microphone picks up the assistant's question and nobody speaks
- **THEN** the assistant's words do not confirm the appointment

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
