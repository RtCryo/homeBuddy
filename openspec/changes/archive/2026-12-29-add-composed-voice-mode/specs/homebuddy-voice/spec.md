# Spec Delta

## ADDED Requirements

### Requirement: Two voice modes
The settings SHALL offer exactly two modes. In the **all-in-one** mode, OpenAI SHALL listen, understand, and speak in one model; this SHALL be the default. In the **composed** mode, three steps SHALL be set separately: speech recognition, the assistant that understands the user and words the answers, and the voice that speaks them. Speech recognition SHALL be either that of the browser, which is the default, or one that runs on the device. Each mode SHALL keep its own choices when the other is selected.

Running actions SHALL NOT be a setting: in both modes the products SHALL run them through their tools, with the same authorization and the same confirmation. An installation from before the modes SHALL keep its provider, model, voices, and keys: OpenAI SHALL become the all-in-one mode, and Claude the composed mode with the browser's recognition.

#### Scenario: Composed conversation
- **WHEN** the composed mode is selected with recognition on the device, Claude, and a voice of the browser, and the user asks for an appointment
- **THEN** the device turns the speech into text, Claude requests calendarBuddy's tool, calendarBuddy stores the appointment, and the browser speaks the answer that Claude worded

#### Scenario: Switch and return
- **WHEN** a user changes from the composed to the all-in-one mode, saves, and later changes back
- **THEN** the recognition, the assistant's model, and the voices are those selected before

#### Scenario: Same confirmation
- **WHEN** the user asks in either mode to delete an appointment
- **THEN** nothing is deleted until the user presses Confirm

#### Scenario: Update of an installation
- **WHEN** an installation that uses Claude is updated to the version with modes
- **THEN** the next conversation uses the composed mode with the same model, voices, and token without a visit to the settings

### Requirement: Recognition is never replaced silently
When the selected speech recognition cannot be used on a device, the element SHALL end or refuse the conversation with a message that names the reason, and SHALL NOT use another recognition.

#### Scenario: Recognition on the device fails
- **WHEN** recognition on the device cannot be loaded or is too slow, and the browser has its own recognition
- **THEN** the conversation does not go on, the message names the reason, and no audio is sent to the browser's speech service

## MODIFIED Requirements

### Requirement: Pressing the button starts a spoken conversation
Pressing the button SHALL start a live conversation in which the user speaks freely, without pressing again for each sentence. The assistant SHALL answer by voice in the language the user speaks, or in the language fixed in the settings. In the composed mode, an automatic language SHALL mean the language of the browser. When the browser lacks the functions that the selected mode and recognition need, or the recognition does not know the language, the element SHALL say so and SHALL NOT request the microphone. The user SHALL be able to interrupt the assistant by speaking. The assistant SHALL ask a short question when a required detail is missing or ambiguous instead of guessing, and SHALL report an action as done only after its tool succeeded.

The conversation SHALL end when the user presses the button again, asks to stop, or says that nothing more is needed; when nobody has spoken for the silence timeout; when the maximum duration is reached; when the page is closed or hidden; when the user signs out; or when the daily limit is reached. Ending SHALL release the microphone and close the provider connection. The microphone SHALL never be active outside a conversation, and an active conversation SHALL be visible at all times.

#### Scenario: Create an appointment
- **WHEN** the user presses the button and says in Russian "создай встречу на завтра в 15:15, звонок из центра занятости" and the family has one member
- **THEN** the appointment is stored for tomorrow at 15:15 in the account's time zone, appears in the open calendar without a reload, and the assistant confirms it in Russian

#### Scenario: Missing detail
- **WHEN** the user says "create an appointment tomorrow" without a time
- **THEN** the assistant asks for the time, and nothing is created until the user answers

#### Scenario: Interrupting
- **WHEN** the user starts speaking while the assistant is speaking
- **THEN** the assistant stops speaking and responds to the new words

#### Scenario: Silence
- **WHEN** nobody speaks for the configured silence timeout and no confirmation window is open
- **THEN** the conversation ends and the browser no longer shows the microphone as in use

#### Scenario: Microphone denied
- **WHEN** the user denies microphone access
- **THEN** no provider session is opened and the element explains how to allow the microphone

#### Scenario: Connection lost
- **WHEN** the provider connection fails during a conversation
- **THEN** the conversation ends with a visible message, the microphone is released, unconfirmed actions are discarded, and completed actions remain

#### Scenario: Browser without speech recognition
- **WHEN** the composed mode uses the browser's speech recognition and the browser has none
- **THEN** the element says that this browser has no speech recognition, and neither the microphone nor a provider session is requested

### Requirement: AI providers are interchangeable
Everything specific to an AI provider SHALL be contained in a provider adapter behind one provider contract covering opening and closing a session, audio, interruptions, tool calls and results, usage, and errors. The embedding contract, MCP tools, confirmation window, spending limit, and stored usage SHALL be the same for every provider. The settings SHALL offer exactly the providers the installed version implements, and a change of provider SHALL apply to the next conversation without a restart or a change in any product. The providers SHALL be OpenAI, which hears and speaks itself and is used in the all-in-one mode, and Claude from Anthropic, which works with text and is the assistant of the composed mode.

#### Scenario: Provider changed in the settings
- **WHEN** a user selects the composed mode with Claude instead of the all-in-one mode and saves the token of their Claude subscription
- **THEN** the next conversation uses it, and calendarBuddy runs unchanged

#### Scenario: Contract verified
- **WHEN** the provider contract tests run
- **THEN** they pass for the OpenAI adapter, the Claude adapter, and a simulated provider with a different connection type

### Requirement: Settings live in one web service
All voice settings SHALL be managed in the web service at `voice.<HOMEBUDDY_DOMAIN>` and SHALL apply to the whole installation. None of them SHALL need to be set in an `.env` file or in a product. Any signed-in homeBuddy account SHALL be able to read and change them. The settings SHALL be: voice control on or off; mode; for the all-in-one mode model and voice; for the composed mode speech recognition, assistant with its model, and voice of the answers; API key per provider; language (automatic or fixed); silence timeout; maximum conversation duration; daily spending limit; time zone of the limit; prices per model; and which registered products voice control may use. The page SHALL show for each registered product whether its tools are reachable. Addresses of products SHALL NOT be editable there, because the user's token is sent to them. Invalid values SHALL be rejected with a message at the field. A change SHALL apply to the next conversation. The page SHALL show when and by which account the settings were last changed.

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

### Requirement: Conversations stay private
Audio SHALL NOT pass through any homeBuddy container. The text of a conversation SHALL pass through voiceBuddy only when the selected provider works with text. This text, tool arguments, tool results, and previews SHALL pass through voiceBuddy only in memory and only as long as the conversation needs them. Audio, transcripts, tool arguments, tool results, and user tokens SHALL NOT be stored by voiceBuddy and SHALL NOT appear in logs, metrics, or traces of any component. Data SHALL go to the AI provider only during a conversation the user started, and only the audio or its text, the assistant's instructions, the context and tool descriptions of the products used, and the results of tools called in that conversation. When the composed mode uses the browser's speech recognition, the browser MAY send audio to the speech service of its manufacturer; homeBuddy SHALL NOT send it anywhere else. With recognition on the device, audio SHALL NOT leave the device. An online voice of the browser MAY send the text of the answers to its maker. Before the first conversation on a device, and again when a setting adds a recipient, the element SHALL name the selected provider, explain which data go to it, say whether the browser's manufacturer may receive the audio and whether the maker of a voice may receive the answers, and start only after the user agrees.

#### Scenario: First use on a device
- **WHEN** a user presses the button for the first time on a device
- **THEN** the notice naming the selected provider is shown, and neither the microphone nor the provider is used until the user agrees

#### Scenario: Search the logs
- **WHEN** an operator searches logs, metrics, traces, and voiceBuddy's database after a conversation for its words, appointment titles, member names, tokens, and the API key
- **THEN** none of them is found

#### Scenario: Conversation with Claude
- **WHEN** a user talks to the assistant in the composed mode with Claude
- **THEN** Anthropic receives text and looked-up data but no audio, and the text is gone from voiceBuddy's memory after the conversation

#### Scenario: Recognition on the device
- **WHEN** a user talks to the assistant with recognition on the device
- **THEN** no request of the page contains audio, and only text and looked-up data reach the provider
