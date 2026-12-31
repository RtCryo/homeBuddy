# Spec Delta

## MODIFIED Requirements

### Requirement: The app is a family board
The app SHALL fill the whole screen without browser controls. While it is visible and the device is charging, the screen SHALL stay on; otherwise the device's own timeout SHALL apply. A charging device that nobody has touched for that time, but at least one minute, SHALL show the app almost black at the lowest brightness. The next touch SHALL only restore it and SHALL NOT reach the page. The app SHALL NOT darken the screen while the microphone is in use. On Android 8 the app SHALL open by itself after the device has restarted. The usual system gestures SHALL lead to the home screen and to other apps, and the app SHALL NOT come back to the front by itself after that.

#### Scenario: On the charger
- **WHEN** the tablet is charging and nobody touches it for an hour while the app is visible
- **THEN** the screen is still on, darkened, and the next touch shows what the page shows by then, which for calendarBuddy is the time and weather unless the family turned that off

#### Scenario: Waking the board
- **WHEN** a user touches the darkened screen where a button is
- **THEN** the app is bright again and the button has not been pressed

#### Scenario: On battery
- **WHEN** the tablet is unplugged and not used
- **THEN** the screen turns off after the time set in Android

#### Scenario: Power cut
- **WHEN** the tablet restarts and nobody touches it
- **THEN** the app shows its product's page as after any load, for calendarBuddy the calendar, which gives way to the time and weather after the family's pause

#### Scenario: Use another app
- **WHEN** a user swipes the system controls in, presses home, and opens another app
- **THEN** that app stays in front until the user returns
