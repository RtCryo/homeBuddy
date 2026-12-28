# Spec Delta

## MODIFIED Requirements

### Requirement: Pressing the button starts a spoken conversation
Pressing the button SHALL start a live conversation in which the user speaks freely, without pressing again for each sentence. The assistant SHALL answer by voice in the language the user speaks, or in the language fixed in the settings. With a provider that relies on the speech functions of the browser, an automatic language SHALL mean the language of the browser. When the browser lacks the functions that the selected provider needs, the element SHALL say so and SHALL NOT request the microphone. The user SHALL be able to interrupt the assistant by speaking. The assistant SHALL ask a short question when a required detail is missing or ambiguous instead of guessing, and SHALL report an action as done only after its tool succeeded.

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
- **WHEN** the selected provider relies on the browser's speech functions and the browser has no speech recognition
- **THEN** the element says that this browser cannot be used with the selected provider, and neither the microphone nor a provider session is requested

### Requirement: AI providers are interchangeable
Everything specific to an AI provider SHALL be contained in a provider adapter behind one provider contract covering opening and closing a session, audio, interruptions, tool calls and results, usage, and errors. The embedding contract, MCP tools, confirmation window, spending limit, and stored usage SHALL be the same for every provider. The settings SHALL offer exactly the providers the installed version implements, and a change of provider SHALL apply to the next conversation without a restart or a change in any product. The providers SHALL be OpenAI, which hears and speaks itself, and Claude from Anthropic, which works with text and relies on the speech functions of the browser.

#### Scenario: Provider changed in the settings
- **WHEN** a user selects Claude instead of OpenAI and saves the token of their Claude subscription
- **THEN** the next conversation uses it, and calendarBuddy runs unchanged

#### Scenario: Contract verified
- **WHEN** the provider contract tests run
- **THEN** they pass for the OpenAI adapter, the Claude adapter, and a simulated provider with a different connection type

### Requirement: Spending is recorded and limited
voiceBuddy SHALL record for each conversation the account, product, provider, model, start, duration, token counts by kind, and the cost computed from the prices in the settings. Token counts SHALL come from the provider's response when voiceBuddy calls the model itself, and from the browser's report otherwise. The daily limit SHALL default to 1.00 USD. When the day's recorded cost reaches it, new conversations SHALL be refused and a running conversation SHALL end after its current response, with a message naming the reason. The settings web service SHALL show the cost of today and of the current month, per day and per product, and SHALL state that the amounts are estimates, so the provider's invoice is authoritative. Usage records SHALL be deleted after 13 months.

#### Scenario: Limit reached before the start
- **WHEN** today's cost has reached the limit and a user presses the button
- **THEN** no provider session is opened and the element says that the daily limit is used up

#### Scenario: Limit reached during a conversation
- **WHEN** a response raises today's cost to the limit
- **THEN** the conversation ends after that response, and completed actions remain

#### Scenario: Price changed
- **WHEN** a user changes a model's price
- **THEN** later usage is priced with the new value and recorded costs do not change

### Requirement: Conversations stay private
Audio SHALL NOT pass through any homeBuddy container. The text of a conversation SHALL pass through voiceBuddy only when the selected provider works with text. This text, tool arguments, tool results, and previews SHALL pass through voiceBuddy only in memory and only as long as the conversation needs them. Audio, transcripts, tool arguments, tool results, and user tokens SHALL NOT be stored by voiceBuddy and SHALL NOT appear in logs, metrics, or traces of any component. Data SHALL go to the AI provider only during a conversation the user started, and only the audio or its text, the assistant's instructions, the context and tool descriptions of the products used, and the results of tools called in that conversation. When a provider relies on the speech functions of the browser, the browser MAY send audio to the speech service of its manufacturer; homeBuddy SHALL NOT send it anywhere else. Before the first conversation with a provider on a device, the element SHALL explain which data go to the selected provider, name it, say when the browser's manufacturer may receive the audio, and start only after the user agrees.

#### Scenario: First use on a device
- **WHEN** a user presses the button for the first time on a device
- **THEN** the notice naming the selected provider is shown, and neither the microphone nor the provider is used until the user agrees

#### Scenario: Search the logs
- **WHEN** an operator searches logs, metrics, traces, and voiceBuddy's database after a conversation for its words, appointment titles, member names, tokens, and the API key
- **THEN** none of them is found

#### Scenario: Conversation with Claude
- **WHEN** a user talks to the assistant while Claude is selected
- **THEN** Anthropic receives text and looked-up data but no audio, and the text is gone from voiceBuddy's memory after the conversation
