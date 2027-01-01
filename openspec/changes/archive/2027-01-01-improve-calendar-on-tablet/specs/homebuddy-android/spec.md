# Spec Delta

## MODIFIED Requirements

### Requirement: The app shows the products' own pages
homeBuddy SHALL provide an Android app that runs on Android 8.0 and later and opens calendarBuddy at `calendar.<HOMEBUDDY_DOMAIN>`. It SHALL show the pages that calendarBuddy serves, so that every function of calendarBuddy's UI can be used in it, and a released change of these pages SHALL appear without an update of the app. The app SHALL NOT contain calendar functions of its own and SHALL NOT call product APIs. The app SHALL show its pages in landscape where the Android version lets it, and turning the device SHALL NOT reload the page or lose input. An input field SHALL stay visible while the on-screen keyboard is open.

#### Scenario: Use the calendar
- **WHEN** a signed-in user creates, edits, repeats, and deletes appointments, changes the view and the member filter, and changes members, colors, and the weather place in the app
- **THEN** each action has the same result as in a browser

#### Scenario: calendarBuddy is updated
- **WHEN** a new version of calendarBuddy with an additional button is deployed and the app loads the page again
- **THEN** the button is there without a new version of the app

#### Scenario: Turn the tablet
- **WHEN** a user has typed a title in the editor and turns the tablet
- **THEN** the page adapts to the new width and the title is still there

#### Scenario: Keyboard covers the lower half
- **WHEN** a user focuses the notes field at the end of the editor
- **THEN** the field can be seen above the on-screen keyboard while typing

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
