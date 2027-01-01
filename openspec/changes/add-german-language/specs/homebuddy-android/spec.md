# Spec Delta

## ADDED Requirements

### Requirement: A product tells the app its language
A product that the app shows and that offers more than English SHALL mark its pages with the language they are shown in (`<html lang>`), at load and at every change without a load. The values the app knows are `en` and `de`.

#### Scenario: The language changes on an open page
- **WHEN** a user chooses Deutsch in the calendar's settings in the app
- **THEN** the page is marked `de` without being loaded again

## MODIFIED Requirements

### Requirement: The app's own screens belong to homeBuddy
The app SHALL be named homeBuddy. Its own screens SHALL be in the language, English or German, in which calendarBuddy's pages were last shown in the app, and in English before that, whatever the language of the device. They SHALL use the homeBuddy brand and the slate palette that `homebuddy-ui-family` defines for pages that belong to no product, and SHALL have touch targets of at least 48 dp and names for assistive technology.

#### Scenario: Not reachable
- **WHEN** the app shows that homeBuddy cannot be reached
- **THEN** the screen has the homeBuddy brand, says what is wrong, and offers to try again and to change the address

#### Scenario: Not reachable in a German family
- **WHEN** the calendar was shown in German, the tablet restarts, and homeBuddy cannot be reached
- **THEN** the app's screen is German
