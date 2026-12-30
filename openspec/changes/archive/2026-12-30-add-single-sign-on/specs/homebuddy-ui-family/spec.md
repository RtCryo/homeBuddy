# Spec Delta

## MODIFIED Requirements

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
