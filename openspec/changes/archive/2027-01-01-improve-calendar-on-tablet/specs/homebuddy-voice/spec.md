# Spec Delta

## MODIFIED Requirements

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
