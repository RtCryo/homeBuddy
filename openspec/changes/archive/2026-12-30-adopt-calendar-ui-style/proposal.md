# Proposal

## Why

calendarBuddy's redesign gave it a calmer interface: a collapsible sidebar instead of a top bar and footer, clear icon buttons, one stepping control, even insets, and nothing that shifts by itself. finanzBuddy and voiceBuddy still have the previous look, and the shared contract still names finanzBuddy as the reference, so the three products look less related with every calendar change.

## What Changes

- **calendarBuddy becomes the reference** for everything the product UIs share. finanzBuddy stays the reference for patterns that only it has defined: data tables, numbered pagination, the detail panel at the side, and the file drop zone.
- **One application shell.** finanzBuddy and voiceBuddy lose the top bar, the breadcrumb, and the footer. The signed-in email and sign-out move to the foot of the sidebar, which can be collapsed to icons. On narrow screens navigation is one compact strip.
- **One set of controls.** Icon buttons for unambiguous actions, the segmented stepping control, selects with even insets, aligned checkboxes, and the same field, button, notice, and dialog sizes in every product.
- **A stable layout.** Loading, changing the page of a list, and scrollbars do not move controls.
- **Product colors stay.** finanzBuddy remains teal, calendarBuddy indigo, voiceBuddy plum, each with its own brand mark. finanzBuddy's soft accent surface becomes strong enough to be seen, and its headings take the navy that the other two products use.
- calendarBuddy's own look does not change.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `homebuddy-ui-family`: calendarBuddy replaces finanzBuddy as the reference for shared anatomy; the shell, the controls, and the stability of the layout become shared requirements.

## Coordinated per-service changes

The per-service changes are created in their repositories as the first task of this change; the links resolve from then on.

| Order | Repository | Change | Delivers |
|---|---|---|---|
| 1 | calendarBuddy | [`publish-shared-ui-reference`](../../../../calendarBuddy/openspec/changes/archive/2026-12-30-publish-shared-ui-reference/proposal.md) | A complete design-system reference that no longer describes itself as a difference from finanzBuddy; no visible change |
| 2 | finanzBuddy | [`adopt-calendar-ui-style`](../../../../finanzBuddy/openspec/changes/archive/2026-12-30-adopt-calendar-ui-style/proposal.md) | Shell, controls, and all workspace pages in the shared style |
| 2 | voiceBuddy | [`adopt-calendar-ui-style`](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-adopt-calendar-ui-style/proposal.md) | Shell and settings pages in the shared style |

authBuddy has no user interface today and needs no change. The pages that [`add-single-sign-on`](../2026-12-30-add-single-sign-on/proposal.md) adds to it follow the new reference from the start.

**Rollout order:** calendarBuddy first, because the others link to its reference. Then finanzBuddy and voiceBuddy in any order, each on its own; voiceBuddy starts preferably after its change [`add-server-speech`](../../../../voiceBuddy/openspec/changes/archive/2026-12-30-add-server-speech/proposal.md) is merged, because that rewrites a section of the settings page. While only some products have moved, they merely look different.

## Non-goals

- A common color palette, a dark theme, or a new typeface.
- A shared component package. Each product keeps its own copy of the styles and components.
- Changes to the sign-in and registration pages: they already look the same in all products, and `add-single-sign-on` replaces them.
- New features, routes, or API changes, and voice control in finanzBuddy.
- The look of the voice button, which already takes the colors of its product.

## Impact

- **calendarBuddy:** `ui/DESIGN_SYSTEM.md`, UI instructions, and its `ui-design-system` and `workspace-shell-ui` specs.
- **finanzBuddy:** `ui/src/index.css`, the shell, shared components, every workspace page, their tests, the design-system reference, and the UI specs. Services and databases do not change.
- **voiceBuddy:** `web/` with its tests and design-system reference. Server and widget do not change.
- **Root:** the contract only. Networks, routes, ports, and scripts stay the same.
- **Users:** sign-out moves from the upper right to the foot of the sidebar in finanzBuddy and voiceBuddy, and finanzBuddy no longer repeats its privacy sentence on every page.
