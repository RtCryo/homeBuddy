# homebuddy-android Specification

## Purpose
Defines the homeBuddy Android app as a family board: how it shows the products' own pages, finds and trusts the homeBuddy computer, handles sign-in and voice control, and what a product must provide to be shown in it.

## Requirements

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

### Requirement: The app finds homeBuddy without DNS
The app SHALL reach the names under `HOMEBUDDY_DOMAIN` at the configured address of the homeBuddy computer, whether or not the network can resolve these names. It SHALL come with the address known when it was built. When homeBuddy cannot be reached, the app SHALL show the address in use and let the user change it; a changed address SHALL be kept across restarts and updates of the app. Only a private IPv4 address SHALL be accepted. This SHALL NOT affect connections to other names or other apps on the device.

#### Scenario: Router without homeBuddy names
- **WHEN** the app starts in a network whose DNS does not know `calendar.<HOMEBUDDY_DOMAIN>`
- **THEN** calendarBuddy opens

#### Scenario: The computer gets another address
- **WHEN** the homeBuddy computer has a new address and the user enters it in the app
- **THEN** calendarBuddy opens, the user is still signed in, and the address is still used after a restart of the tablet

#### Scenario: Invalid address
- **WHEN** a user enters `192.168.1` or `8.8.8.8`
- **THEN** the app explains what is expected and keeps the previous address

### Requirement: The app trusts only homeBuddy's CA for homeBuddy's names
The app SHALL accept a server certificate for a name under `HOMEBUDDY_DOMAIN` only when it is valid for this name and signed by the CA of the installation that the app was built for. It SHALL NOT trust this CA for any other name. It SHALL NOT offer to continue after a certificate error, and SHALL NOT use unencrypted connections to homeBuddy. The device SHALL NOT need an installed CA certificate or a screen lock. The app SHALL NOT contain any private key of the installation.

#### Scenario: Renewed server certificate
- **WHEN** the bootstrap has renewed the server certificate, with a new key, signed by the same CA
- **THEN** the app works without a change on the tablet

#### Scenario: Another server answers
- **WHEN** another computer answers at the configured address with a certificate from another CA
- **THEN** the app shows that it cannot verify homeBuddy, sends no request to that computer, and offers no way around it

#### Scenario: New CA
- **WHEN** the bootstrap has created a new CA
- **THEN** the app says that it has to be installed again from the homeBuddy computer

### Requirement: The app signs in like a browser of its own
Signing in SHALL happen on authBuddy's pages inside the app as `homebuddy-single-sign-on` defines. For this contract the app SHALL count as a browser of its own: its sign-in is separate from the browsers on the device, SHALL survive restarts of the app and the tablet, and SHALL last as long as that capability allows. The app SHALL NOT read, log, or export passwords, tokens, or cookies, and its data SHALL NOT be part of device backups.

#### Scenario: Restart
- **WHEN** a user has signed in and the tablet restarts
- **THEN** the calendar opens without a sign-in form

#### Scenario: Sign out in the app
- **WHEN** a user signs out in the app while a browser on the tablet is signed in
- **THEN** the app shows the sign-in page and the browser stays signed in

### Requirement: Voice control works in the app
The voice button SHALL work in the app as `homebuddy-voice` defines, in both modes, including interruptions, the confirmation window, and the notice before the first conversation. The app SHALL grant the microphone only to pages of a product that embeds voice control, and SHALL ask for Android's microphone permission when a conversation first needs it. A conversation SHALL start only by pressing the button. Leaving the app or turning the screen off SHALL end the conversation and release the microphone.

#### Scenario: Create an appointment by voice
- **WHEN** the user presses the button, asks for an appointment tomorrow at 15:15, and confirms it
- **THEN** it is stored and appears in the open calendar, and the answer is heard from the tablet

#### Scenario: Leave the app
- **WHEN** a user presses the home button during a conversation
- **THEN** the conversation ends, and the microphone is released

#### Scenario: Permission denied
- **WHEN** a user denies Android's microphone permission
- **THEN** no conversation starts, the page explains how to allow the microphone, and the calendar works

#### Scenario: Another page asks for the microphone
- **WHEN** a page of any other host, authBuddy and the voice settings included, asks for the microphone
- **THEN** the app refuses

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

### Requirement: The app recovers by itself
When a page cannot be opened because homeBuddy or the network is not available, the app SHALL say so in its own screen instead of the web engine's error page, SHALL try again by itself at least every 30 seconds while it is visible, and SHALL open the page as soon as homeBuddy answers. A page that is already open SHALL stay open during an interruption. When the web engine stops, the app SHALL open the calendar again without the user.

#### Scenario: The computer starts later than the tablet
- **WHEN** the app starts while the homeBuddy computer is off, and the computer is started afterwards
- **THEN** the app says that homeBuddy cannot be reached, and the calendar opens by itself at most 30 seconds after homeBuddy answers

#### Scenario: Short interruption while editing
- **WHEN** the Wi-Fi is gone for a minute while a user types in the editor
- **THEN** the editor and its input stay, and the appointment can be saved afterwards

#### Scenario: The web engine stops
- **WHEN** Android ends the web engine to free memory
- **THEN** the calendar is shown again, and the app does not close

### Requirement: The app opens only homeBuddy's pages
The app SHALL open only the pages of the products it shows, of authBuddy, and of voiceBuddy's settings; in this change the only product is calendarBuddy. Every other web address SHALL open in the device's browser and never in the app; addresses that are not `https` SHALL be ignored. From a page that a link opened, the system's back control SHALL lead back to the page before. Pages SHALL NOT get access to functions or files of the device other than the microphone.

#### Scenario: Voice settings
- **WHEN** the voice button links to the voice settings and the user follows the link and then goes back
- **THEN** the settings open in the app, and afterwards the calendar is shown

#### Scenario: Weather credit
- **WHEN** a user follows the link to the source of the weather data
- **THEN** it opens in the device's browser and the app keeps the calendar

#### Scenario: Foreign page
- **WHEN** a page tries to send the app to `https://example.com` or to a `file:` or `intent:` address
- **THEN** the app does not show it, and nothing but a web address is passed to another app

### Requirement: Products shown in the app are ready for a board
A product that the app shows SHALL keep its visible page current by itself: a change made on another device SHALL appear within two minutes, without a reload and without closing a dialog or losing input. When reading fails, the page SHALL keep what it shows and try again. Its pages, authBuddy's, and the voice framework SHALL work in the web engine of version 138, which the tablet has, and SHALL be usable by touch at widths from 360 px.

#### Scenario: Appointment added on a phone
- **WHEN** the calendar is open on the tablet and an appointment for today is added on a phone
- **THEN** it appears on the tablet within two minutes, and nobody has touched the tablet

#### Scenario: Refresh while typing
- **WHEN** data changed on another device while the editor has unsaved input on the tablet
- **THEN** the editor stays open with its input

#### Scenario: Reading fails
- **WHEN** homeBuddy restarts while the calendar is open
- **THEN** the appointments stay visible, and later changes appear once homeBuddy answers again

### Requirement: The app's own screens belong to homeBuddy
The app SHALL be named homeBuddy. Its own screens SHALL be in the language, English or German, in which calendarBuddy's pages were last shown in the app, and in English before that, whatever the language of the device. They SHALL use the homeBuddy brand and the slate palette that `homebuddy-ui-family` defines for pages that belong to no product, and SHALL have touch targets of at least 48 dp and names for assistive technology.

#### Scenario: Not reachable
- **WHEN** the app shows that homeBuddy cannot be reached
- **THEN** the screen has the homeBuddy brand, says what is wrong, and offers to try again and to change the address

#### Scenario: Not reachable in a German family
- **WHEN** the calendar was shown in German, the tablet restarts, and homeBuddy cannot be reached
- **THEN** the app's screen is German

### Requirement: A product tells the app its language
A product that the app shows and that offers more than English SHALL mark its pages with the language they are shown in (`<html lang>`), at load and at every change without a load. The values the app knows are `en` and `de`.

#### Scenario: The language changes on an open page
- **WHEN** a user chooses Deutsch in the calendar's settings in the app
- **THEN** the page is marked `de` without being loaded again
