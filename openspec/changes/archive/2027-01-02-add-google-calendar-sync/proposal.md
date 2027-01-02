# Proposal

## Why

The family wants its appointments on its phones too. Phones show Google Calendar, but none can reach homeBuddy, which stays closed to the internet. When calendarBuddy and a Google calendar hold the same appointments, they appear on the phones without an app or an integration of their own.

## What Changes

- **calendarBuddy synchronizes with the main calendar** of one Google account, in both directions, every 15 seconds unless the family chooses another interval from 10 to 60 seconds.
- **The synchronization is set up in the calendar's settings:** a checkbox, and when it is on, the Google account and the interval. Only calendarBuddy holds the access to Google.
- **It needs no voice control.** OpenAI and Claude can read and change all appointments, also those from Google; the design records what this means for Google's terms.
- **calendarBuddy gets a controlled way out.** A relay like voiceBuddy's lets it reach two fixed Google hosts and nothing else. homeBuddy still accepts no connection from the internet.

## Capabilities

### New Capabilities

None in the root. calendarBuddy adds `google-calendar-sync`.

### Modified Capabilities

- `homebuddy-container-hardening`: a second egress relay, for calendarBuddy, with its fixed destinations.
- `homebuddy-deployment`: the networks of that relay.
## Coordinated per-service changes

| Order | Repository | Change | Delivers |
|---|---|---|---|
| 1 | root | this change, tasks 2 | The contract for the relay and the check that enforces it |
| 2 | calendarBuddy | [`add-google-calendar-sync`](../../../../calendarBuddy/openspec/changes/archive/2027-01-02-add-google-calendar-sync/proposal.md) | Connection, synchronization, relay, settings |
| 3 | root | this change, remaining tasks | Documentation and verification of the whole system |

authBuddy, finanzBuddy, voiceBuddy, and androidBuddy are not changed.

## Non-goals

- An Alexa skill, a Google integration, or anything that runs in a cloud.
- Opening an assistant from homeBuddy. "Google" as a third voice choice was built and tried on the tablet, and the owner removed it on 2027-01-02. What an assistant adds to the account's main calendar still arrives.
- Other calendars of the account, and one calendar for each member.

## Impact

- **Privacy:** appointments in the connected calendar are stored at Google, and what is spoken to an assistant goes to its maker. Without a connection nothing changes.
- **Costs:** none expected. The Calendar API is free at this volume, and no paid service is added.
- **Owner:** creates a Google Cloud project once and enters its client id and secret in calendarBuddy's `.env`.
- **Host:** one more small container and two networks.
