# homebuddy-ui-family Specification

## Purpose
Keeps homeBuddy product UIs consistent while making each product recognizable.

## Requirements

### Requirement: Product UIs share one component anatomy
Every product UI and authBuddy's UI SHALL follow the calendarBuddy design-system anatomy: typography, spacing, sizing, radii, elevation, focus outline, motion, breakpoints, application shell, authentication layout, buttons, icons, fields, selectors, notices, dialogs, and empty, loading, and error states, using the same CSS token names. The authentication layout SHALL be used only by authBuddy's UI. Data tables, numbered pagination, side panels for details, and file drop zones SHALL follow the finanzBuddy reference, which builds them from the shared tokens and controls. Each product and authBuddy's UI SHALL keep its own design-system reference. The references other than calendarBuddy's SHALL link to the calendarBuddy reference and record every deviation with its rationale.

#### Scenario: Same control in two products
- **WHEN** a user sees a primary button, a select, or a notice in calendarBuddy and in finanzBuddy
- **THEN** shape, size, typography, and interaction states are the same

#### Scenario: Same table in two products
- **WHEN** a user sees a data table in finanzBuddy and in voiceBuddy
- **THEN** header, row, and cell treatment are the same

#### Scenario: A shared pattern changes
- **WHEN** a product needs a shared pattern to look or behave differently for everyone
- **THEN** the reference that owns the pattern is changed first, and a product that has not followed yet records the deviation

### Requirement: Each product has its own identity and shared semantics
Each product SHALL have its own primary palette and brand mark, distinguishable from every other product: finanzBuddy teal `#167D68`, calendarBuddy indigo `#4F46B8`, voiceBuddy plum `#8A3A7B`. authBuddy's UI belongs to no product and SHALL use the homeBuddy brand with the neutral slate `#475569`, whichever product the user came from. The voice framework embedded in a product SHALL use that product's palette, not voiceBuddy's. Semantic success, warning, danger, info, and neutral colors SHALL be identical in all products. Every palette SHALL meet WCAG 2.2 AA for its documented text and control pairs.

#### Scenario: Switch between products
- **WHEN** a user opens calendarBuddy after finanzBuddy
- **THEN** the brand and accent color show a different product while errors and warnings look the same

#### Scenario: Sign in from different products
- **WHEN** a user reaches the sign-in page from finanzBuddy and later from calendarBuddy
- **THEN** both times it has the same homeBuddy brand and slate accent, and names the product the user came from

#### Scenario: Add a palette
- **WHEN** a new product introduces its palette
- **THEN** the palette's contrast is verified and it is recorded here with its primary color

### Requirement: Product workspaces share one shell
The signed-in workspace of every product SHALL consist of a sidebar and the page content, without a top bar, a breadcrumb, or a footer. The sidebar SHALL show the product's brand, its navigation with the current page marked, and at its foot the signed-in email and sign-out. Above 680 px a control SHALL collapse the sidebar to icons and expand it again; it SHALL be expanded at first, and the browser SHALL remember the choice per product. At 680 px or less the sidebar SHALL become one horizontal strip with the brand, the navigation as icons, and sign-out; where the width does not suffice, the brand SHALL be reduced to its mark. At 1200 px or less a product MAY instead show neither sidebar nor strip and open the expanded sidebar over the page from a menu button at the left of the page's heading or of a bar that holds the page's controls; it SHALL be closed at every page load, and Back, Escape, and a press outside SHALL close it. Links and sign-out SHALL keep their accessible names in every form and show a tooltip where their text is not visible.

#### Scenario: Move between products
- **WHEN** a signed-in user opens finanzBuddy, calendarBuddy, and voiceBuddy in turn
- **THEN** brand, navigation, email, and sign-out are at the same place in each of them

#### Scenario: Collapse the sidebar
- **WHEN** a user collapses the sidebar in one product and reloads the page
- **THEN** it is still collapsed there, the content uses the freed width, and the other products are not affected

#### Scenario: Menu button on a tablet
- **WHEN** a product that uses the menu button is loaded in a window of 961 px
- **THEN** its page uses the whole width, and the menu button opens brand, navigation, email, and sign-out

#### Scenario: Product without the menu button
- **WHEN** a product that does not use this option is loaded in a window of 961 px
- **THEN** it shows its sidebar as before

#### Scenario: Narrow screen
- **WHEN** a user views any workspace page at 360 px
- **THEN** every navigation link and sign-out can be reached, directly or from the menu button, without scrolling sideways

#### Scenario: Assistive technology
- **WHEN** the sidebar is collapsed or shown as a strip
- **THEN** every link and sign-out is announced with the same name as in the expanded sidebar

### Requirement: Product controls look and behave the same
An action with an unambiguous symbol, such as previous, next, add, edit, delete, close, back, download, or sign-out, SHALL be shown as an icon button with a tooltip, an accessible name that says what it acts on where several exist, and a target of at least 44 by 44 px. A page's main action, Save, Cancel, and choices with consequences SHALL keep their text. Previous and next SHALL form one segmented control together with what stands between them. A select's arrow SHALL have the same distance from the right edge as its text from the left, and long values SHALL NOT run under it. A checkbox or radio button SHALL be aligned with the middle of its label's first line. Icons SHALL be drawn in one stroke style and SHALL NOT be text characters.

#### Scenario: Edit one of several items
- **WHEN** a user hovers over or focuses the edit button of one item in a list
- **THEN** its tooltip and accessible name say that it edits this item

#### Scenario: Consequential choice
- **WHEN** a user is asked to confirm a deletion
- **THEN** the choices are written as text

#### Scenario: Page through a list
- **WHEN** a user views the page controls of a list
- **THEN** previous and next are the ends of one segmented control, and each part shows its own focus outline without being covered

### Requirement: Product layouts do not shift by themselves
Loading data, changing the page or period of a view, showing a status text, and the appearance of a scrollbar SHALL NOT move the controls that the user is operating. While new data replaces shown data, the previous data SHALL stay visible with a loading status.

#### Scenario: Change the page of a list
- **WHEN** a user activates "next" repeatedly in a list whose pages have equally many rows
- **THEN** the control stays under the pointer while each page loads

#### Scenario: Short and long pages
- **WHEN** a user moves from a page that needs a scrollbar to one that does not
- **THEN** sidebar and content keep their horizontal position
