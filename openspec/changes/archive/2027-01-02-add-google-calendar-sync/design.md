# Design

## Context

See proposal.md for the motivation. Facts that shape the approach:

- homeBuddy must not be reachable from the internet, so Google cannot call it. Every container is without outbound access except Traefik's ingress network and voiceBuddy's relay.
- The tablet (SM-T230NZ) runs Android 8.0. Gemini needs Android 9 and the Alexa app Android 10. Google Assistant is installed and selected there, but Google has been removing it from Android since September 2026, and whether it still answers has not been tried.
- The owner has an Echo speaker. Whether it writes one-off and repeating events to a linked Google calendar has not been tried.

## Goals / Non-Goals

**Goals:** the family's appointments on its phones; a way out limited to what it needs.

**Non-Goals:** the synchronization itself, designed in [calendarBuddy](../../../../calendarBuddy/openspec/changes/archive/2027-01-02-add-google-calendar-sync/design.md).

## Decisions

### 1. Google Calendar is the meeting point

Phones show Google Calendar, and calendarBuddy reads and writes the main calendar there. The connection belongs to calendarBuddy, because it is a store of appointments and needs no voice control.

### 2. No assistant outside homeBuddy

The change first offered "Google" as a third voice choice, which opened Google Assistant from the calendar. It was built and tried on the tablet. The assistant does not understand the name of a calendar, adds to the main calendar only, assigns no participants, stays in front of the calendar after it has saved, and offers nothing by which homeBuddy could tell what it is doing. The owner removed the choice on 2027-01-02 and kept the synchronization, which uses the main calendar of the account. "Hey Google" therefore still works, without anything in voiceBuddy or androidBuddy, whose changes went with the choice.

### 3. A relay of its own

calendarBuddy gets the container `calendarbuddy-egress`, built like voiceBuddy's: nginx passes TLS through and accepts only fixed server names. The hosts are `oauth2.googleapis.com` (tokens) and `www.googleapis.com` (calendar). `accounts.google.com` is opened by the user's browser only.

Sharing voiceBuddy's relay would connect two products and give each the other's destinations. The relay joins `calendarbuddy-google`, a network with calendar-api only, and not `calendarbuddy-backend`, so it cannot reach PostgreSQL. Both networks are created by calendarBuddy's Compose file; the bootstrap does not change.

`www.googleapis.com` serves many Google APIs. The relay cannot tell them apart, because it does not decrypt. The token's narrow permissions limit what calendarBuddy can do with them.

## Results of the trial

**Google Assistant on the tablet, 2027-01-01.** Opened over USB with `VOICE_COMMAND` and asked in German by keyboard; speaking and "Ok Google" were not tried.

- It opens listening at once, without a further touch, and answers.
- A one-off appointment works: it repeats the details, asks whether to save, and the event was in the primary calendar of one of the two Google accounts on the tablet.
- A weekly appointment did not work in three wordings. Twice it offered a single appointment with the words for the repetition in the title; once it created a weekly reminder in Google Tasks, without asking. Google Tasks is not part of the synchronization. Repeating appointments are therefore entered in homeBuddy or Google Calendar itself.
- The event has the time zone `Europe/Amsterdam`, the one set on the tablet, while the homeBuddy account uses `Europe/Berlin`.

**Echo and Gemini:** not tried.

**Decision of the owner, 2027-01-02:** leave Alexa aside and go on, for Google Assistant with "Ok Google". The Echo stays untested and is not verified in this change. The synchronization does not depend on the assistant, so appointments an Echo writes to the connected calendar are synchronized like any other.

## Risks / Trade-offs

- [Google's terms for AI, in force from February 1, 2027] → Accepted by the owner; see the decision below.
- [Google's API terms limit permanent copies of its data unless the owner of the content permits them] → The family stores its own appointments.
- [Appointments leave the house] → Off until connected, with a notice before the connection.

## Decision: the synchronization works with every voice mode

Read on 2027-01-01, as an interpretation and not as legal advice:

- The synchronization alone uses no AI and is not covered by the [terms for AI tools](https://workspace.google.com/terms/ai-tools).
- These terms also name software that "systematically retrieves user data for indexing, embedding, or querying by an AI model" and then require Google's own MCP servers. If a Google calendar is connected and OpenAI or Claude is selected, that assistant reads appointments that came from Google. This is probably covered.

The owner decided on 2027-01-01: **the synchronization works whichever voice mode is selected.** It runs on a timer without any AI, and "Hey Buddy" and a synchronized phone can be used together. This replaces an earlier decision of the same day that switched OpenAI and Claude off while a calendar is connected.

What remains is the second point above: with OpenAI or Claude selected, the model reads the appointments of homeBuddy when somebody asks for them, and some of them came from Google. Google could object to this and end the access of the owner's project. The synchronization would then stop with "access ended"; the appointments stay in homeBuddy. If the terms or their interpretation change, calendarBuddy can withhold its tools while a calendar is connected, without a change to the synchronization.

## Migration Plan

Nothing changes for an installation that does not connect an account. To go back, disconnect in the settings and install the previous versions; appointments stay on both sides.
