# homebuddy-voice Specification

## Purpose
Defines how homeBuddy products gain voice control through voiceBuddy: how the voice framework is embedded, how a conversation behaves, how products publish their actions as MCP tools, how critical actions are confirmed, how AI providers are exchanged, and which rules apply to settings, spending, and privacy.

## Requirements

### Requirement: voiceBuddy provides voice control to every product
An installation SHALL run exactly one voice service, voiceBuddy, which provides the voice framework, the session API, the settings web service, and the only client that calls the products' tools for the assistant. A product SHALL become controllable by voice by publishing its actions as Model Context Protocol (MCP) tools, and SHALL offer the voice button by embedding the framework. voiceBuddy SHALL NOT contain product-specific behavior, SHALL act on product data only through these tools, and SHALL NOT call another product API or read a product's database. Integrating another product, or adding, changing, or removing a tool, SHALL NOT require a change to voiceBuddy's code.

#### Scenario: Second product
- **WHEN** another product publishes its tools and is registered in voiceBuddy's deployment configuration
- **THEN** users control that product by voice without a new voiceBuddy release

#### Scenario: voiceBuddy is down
- **WHEN** voiceBuddy is stopped and a user opens calendarBuddy
- **THEN** calendarBuddy works as before without the voice button, and shows no error

### Requirement: Products embed the framework the same way
voiceBuddy SHALL serve the framework as one self-contained script that defines the custom element `homebuddy-voice`, under the path `/voice/`, together with the browser API it uses under `/voice/api/`. A product UI that embeds it SHALL proxy `/voice/` on its own origin to voiceBuddy, load the script, place one element, and give it the product's name, a function returning the current user token, a function returning what the page currently shows, and a function called after data has changed. A product MAY also register page actions, such as opening a date. The product MAY also give a function that is called when a conversation begins and when it ends, for example so that the page does not take a talking user for an absent one; it is optional and does not change the version of the embedding contract. A page action SHALL only change what the page displays and SHALL NOT read or change stored data. The element SHALL state the version of this embedding contract it implements and SHALL refuse a registration for another major version with a console error, without affecting the product.

The element SHALL isolate its styles from the product, SHALL take colors, radii, and fonts from the product's design tokens, and SHALL follow `homebuddy-ui-family`. It SHALL NOT read the product's storage. The framework SHALL send the user token only to `/voice/api/` on the product's own origin, never to the AI provider.

By default the button SHALL float in the lower right corner, and the element SHALL keep a fixed distance from the corner and reserve room at the end of the page, so that the button hides no content. A product MAY set the distances from the right and the bottom and the reserved room with the CSS custom properties `--homebuddy-voice-right`, `--homebuddy-voice-bottom`, and `--homebuddy-voice-space`; the safe area SHALL always be added to the distances. It MAY also set the size of the button with `--homebuddy-voice-size`, move it sideways by a share of its own width with `--homebuddy-voice-shift`, put the status line above it with `--homebuddy-voice-direction`, limit that line with `--homebuddy-voice-status-width`, and set its colors with `--homebuddy-voice-background`, `--homebuddy-voice-color`, and `--homebuddy-voice-ring`, for example to center a larger button in a bar. A product that reduces the reserved room SHALL itself make sure that every control can be moved out from under the button. These properties are optional and do not change the version of the embedding contract.

#### Scenario: Button in calendarBuddy
- **WHEN** a signed-in user opens calendarBuddy
- **THEN** a floating microphone button in calendarBuddy's colors is shown on every page, in the lower right corner or in the middle of the bar that holds the controls, without hiding the last row of content

#### Scenario: Signed out
- **WHEN** the token function returns no token
- **THEN** no button is shown and no request is sent to voiceBuddy

#### Scenario: Keyboard and screen reader
- **WHEN** a user operates the button with a keyboard or screen reader
- **THEN** it can be focused and activated, and its name and state (ready, connecting, listening, speaking, working, waiting for confirmation) are announced

#### Scenario: Product sets nothing
- **WHEN** a product embeds the element without any of these properties
- **THEN** the button has its default distance and the end of the page stays free for it

#### Scenario: Product keeps content clear itself
- **WHEN** a product sets its own distances and a reserved room of 0
- **THEN** the button floats at these distances, and the element adds no empty strip to the page

### Requirement: Pressing the button starts a spoken conversation
Pressing the button SHALL start a live conversation in which the user speaks freely, without pressing again for each sentence. The assistant SHALL answer by voice in the language the user speaks, or in the language fixed in the settings. In the composed mode, an automatic language SHALL mean the language of the browser. When the browser cannot record or play sound, or the speech service of the composed mode is not ready or does not know the language, the element SHALL say so and SHALL NOT request the microphone. The user SHALL be able to interrupt the assistant by speaking. The assistant SHALL ask a short question when a required detail is missing or ambiguous instead of guessing, and SHALL report an action as done only after its tool succeeded.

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
- **WHEN** the composed mode is selected and the browser has no speech recognition of its own
- **THEN** the conversation works, because homeBuddy recognizes the speech

### Requirement: Products publish their actions as MCP tools
A product that can be controlled by voice SHALL serve an MCP endpoint over the Streamable HTTP transport at the path `/mcp` of its API. The endpoint SHALL NOT be reachable through Traefik or a UI proxy. Each tool SHALL have a name unique within the product, an English description of its effect, a JSON Schema for its parameters that rejects unknown properties, and explicit values for the annotations `readOnlyHint` and `destructiveHint`. A tool that changes data SHALL also declare whether it needs confirmation, as defined in "Critical actions are confirmed by pressing a button"; voiceBuddy SHALL NOT offer the model a data-changing tool without this declaration.

A tool SHALL run the same validation, authorization, and domain rules as the product's own API, for the account of the relayed user token. It SHALL return a concise structured result, or an error message that can be told to the user, and SHALL NOT return tokens or data of another account. A product SHALL publish the read-only tool `get_context`, which returns the background the assistant needs, such as the current date and time zone. After a tool has changed data, a page showing that product SHALL refresh what it shows.

#### Scenario: Tool discovery
- **WHEN** a conversation starts in calendarBuddy
- **THEN** voiceBuddy reads calendarBuddy's current tool list and offers the tools to the model without calendar-specific code

#### Scenario: Product rejects the action
- **WHEN** a tool call breaks one of the product's rules, such as an end before the start
- **THEN** nothing is stored, the error equals that of the product's API, and the assistant tells the user the reason

#### Scenario: Account isolation
- **WHEN** a tool is called with the identifier of another account's appointment
- **THEN** it answers that the appointment was not found, and the other account's data is unchanged

#### Scenario: Call without a token
- **WHEN** a client calls `/mcp` without a valid token for the product's audience
- **THEN** it receives 401 and no tool runs

#### Scenario: Endpoint not reachable from a browser
- **WHEN** a browser requests `/mcp` or `/api/mcp` on any homeBuddy host
- **THEN** the request does not reach an MCP endpoint

#### Scenario: Expired sign-in
- **WHEN** a product answers a tool call with 401
- **THEN** the conversation ends and the page's normal sign-in flow starts

#### Scenario: Product unavailable
- **WHEN** a product's MCP endpoint does not answer
- **THEN** the assistant says that this product is currently not available, and tools of other products still work

### Requirement: One assistant works across products
A conversation started in any product SHALL be able to use the tools of every product that is registered, switched on in the settings, and permitted by the user's token. It SHALL start with the tools of the product it was started in. Tools of other products SHALL be loaded only when the conversation needs them, so that the cost and accuracy of a conversation do not depend on the number of registered products.

#### Scenario: Command for another product
- **WHEN** a second product is registered and a user in calendarBuddy gives a command that belongs to it
- **THEN** the assistant loads that product's tools in the same conversation and carries out the command

#### Scenario: Many products
- **WHEN** many products are registered and a user only creates an appointment in calendarBuddy
- **THEN** only calendarBuddy's tools and a short list of the available products are sent to the model

#### Scenario: Product switched off
- **WHEN** a product is switched off in the settings
- **THEN** new conversations neither list nor call its tools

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

### Requirement: AI providers are interchangeable
Everything specific to an AI provider SHALL be contained in a provider adapter behind one provider contract covering opening and closing a session, audio, interruptions, tool calls and results, usage, and errors. The embedding contract, MCP tools, confirmation window, spending limit, and stored usage SHALL be the same for every provider. The settings SHALL offer exactly the providers the installed version implements, and a change of provider SHALL apply to the next conversation without a restart or a change in any product. The providers SHALL be OpenAI, which hears and speaks itself and is used in the all-in-one mode, and Claude from Anthropic, which works with text and is the assistant of the composed mode.

#### Scenario: Provider changed in the settings
- **WHEN** a user selects the composed mode with Claude instead of the all-in-one mode and saves the token of their Claude subscription
- **THEN** the next conversation uses it, and calendarBuddy runs unchanged

#### Scenario: Contract verified
- **WHEN** the provider contract tests run
- **THEN** they pass for the OpenAI adapter, the Claude adapter, and a simulated provider with a different connection type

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
In the all-in-one mode, audio SHALL NOT pass through any homeBuddy container. In the composed mode, the user's audio and the spoken answers SHALL pass only through the product's proxy, voiceBuddy, and its speech service, only during a conversation the user started, only in memory, and only as long as it takes to recognize or play them; this audio SHALL NOT leave homeBuddy. The speech service SHALL receive no account. The text of a conversation SHALL pass through voiceBuddy only when the selected provider works with text. This text, tool arguments, tool results, and previews SHALL pass through voiceBuddy only in memory and only as long as the conversation needs them. Audio, transcripts, tool arguments, tool results, and user tokens SHALL NOT be stored by voiceBuddy or the speech service and SHALL NOT appear in logs, metrics, or traces of any component. Data SHALL go to the AI provider only during a conversation the user started, and only the audio or its text, the assistant's instructions, the context and tool descriptions of the products used, and the results of tools called in that conversation. Before the first conversation on a device, and again when a setting adds a recipient, the element SHALL name the selected provider, explain which data go to it, say for the composed mode that the homeBuddy computer receives the audio, and start only after the user agrees.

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
- **WHEN** a user agreed to recognition on the device before the speech service replaced it
- **THEN** the notice is shown again and names the homeBuddy computer for the audio before any audio is sent

#### Scenario: Audio stays at home
- **WHEN** a user talks to the assistant in the composed mode
- **THEN** no audio is in a request to the internet, a file, or a log

### Requirement: New products join voice control in an umbrella change
An umbrella change that adds voice control to a product SHALL add the network `<service>-voice` to the bootstrap, the Compose files, and the architecture documentation, register the product's MCP endpoint in voiceBuddy's deployment configuration, and include a per-service change that publishes the tools according to this capability. When the product's UI embeds the voice button, the same umbrella change SHALL add the UI to `voicebuddy-embed` and allow the microphone on the product's hosts at the edge.

#### Scenario: finanzBuddy joins later
- **WHEN** finanzBuddy gets voice control
- **THEN** its umbrella change contains the network, the registration, the microphone permission, and a finanzBuddy change with its MCP tools, and no change to voiceBuddy's code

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

### Requirement: homeBuddy hears and speaks itself
In the composed mode, a speech service in the homeBuddy stack SHALL recognize the user's speech and speak the answers. It SHALL work the same on every device and SHALL NOT require more of a device than recording and playing sound in the browser. It SHALL work without any connection outside the stack and at no cost per use. Using it SHALL NOT require a change to a product or its proxy.

#### Scenario: Old tablet
- **WHEN** a user talks to Claude on a tablet that cannot run speech models
- **THEN** the speech is recognized and the answers are heard as on the computer

#### Scenario: Pause
- **WHEN** nobody speaks for 15 seconds during a conversation
- **THEN** the microphone is not interrupted and the device plays no tones

### Requirement: Speech is never replaced silently
When the speech service fails, is too slow, or does not know the language, the element SHALL end or refuse the conversation with a message that names the reason. It SHALL NOT use a recognition or a voice of the browser, and SHALL NOT change to the all-in-one mode.

#### Scenario: Speech service fails
- **WHEN** the speech service does not answer and the browser has a recognition and voices of its own
- **THEN** the conversation does not go on, the message names the reason, and no audio is sent to another service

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
