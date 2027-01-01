# Spec Delta

## MODIFIED Requirements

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
