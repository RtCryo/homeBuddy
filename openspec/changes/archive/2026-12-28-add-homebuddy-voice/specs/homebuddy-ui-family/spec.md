# Spec Delta

## MODIFIED Requirements

### Requirement: Each product has its own identity and shared semantics
Each product SHALL have its own primary palette and brand mark, distinguishable from every other product: finanzBuddy teal `#167D68`, calendarBuddy indigo `#4F46B8`, voiceBuddy plum `#8A3A7B`. The voice framework embedded in a product SHALL use that product's palette, not voiceBuddy's. Semantic success, warning, danger, info, and neutral colors SHALL be identical in all products. Every palette SHALL meet WCAG 2.2 AA for its documented text and control pairs.

#### Scenario: Switch between products
- **WHEN** a user opens calendarBuddy after finanzBuddy
- **THEN** the brand and accent color show a different product while errors and warnings look the same

#### Scenario: Add a palette
- **WHEN** a new product introduces its palette
- **THEN** the palette's contrast is verified and it is recorded here with its primary color
