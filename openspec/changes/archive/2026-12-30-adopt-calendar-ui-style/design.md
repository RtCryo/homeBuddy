# Design

## Context

See [proposal.md](proposal.md) for the motivation. The UIs are separate React applications, each with one `index.css` holding tokens and shared classes. Token names are already identical, so most differences lie in the shell, in control anatomy, and in finanzBuddy's page-specific styles (3,252 lines against 346 in calendarBuddy).

| Part | calendarBuddy today | finanzBuddy today | voiceBuddy today |
|---|---|---|---|
| Shell | Sidebar with email and sign-out, collapsible | Sidebar, 82 px top bar with breadcrumb and "Sign out", footer | The same as finanzBuddy, with a slogan in the footer |
| Active navigation | Soft accent surface, dark accent text | Success colors | Like calendarBuddy |
| Soft accent surface | `#EEEDFA`, clearly visible | `#F7FBF9`, almost white | `#F7EDF5` |
| Strong text | `#1E2A4A` | `#172B4D` | `#1E2A4A` |
| Fields | 46 px, own select arrow | 50 px; filters 38 px; native arrows in some forms | 46 px, native arrows |
| Icon-only actions | `IconButton`, 44 px | 36 px round close button, download button, text "Edit" and "Delete" | None |
| Previous and next | Segmented `Stepper` | Text buttons (documents), separate arrows and numbers (history) | None |
| Icons | SVG, one stroke style | SVG in several weights, and characters such as `▤`, `◷`, `↔`, `＋` | SVG |
| Page heading | Title and action | Title, description, action | Title, description |

calendarBuddy's reference currently lists only its differences from finanzBuddy, so it cannot serve as a reference yet.

## Goals / Non-Goals

**Goals:** one place that defines each shared pattern; the same frame and controls in all products; no loss of function, accessibility, or data density in finanzBuddy.

**Non-Goals:** identical source code in the products, and restyling calendarBuddy.

## Decisions

### 1. calendarBuddy's reference becomes complete and owns the shared anatomy

It takes over the token catalog, typography, sizes, focus, motion, and accessibility rules that it only links to today. finanzBuddy's reference shrinks to its palette, its deviations, and the patterns it owns. A pattern has exactly one owner, so two references cannot contradict each other.

*Alternative:* move the reference to the root workspace. Rejected for now: the running code beside a reference keeps it honest, and the root holds contracts, not implementation notes.

### 2. Styles and components are copied, not packaged

`AppShell`, `IconButton`, `Icons`, `Stepper`, and the related CSS are small. A package would need its own repository, releases, and updates in three products. This keeps the existing decision; it can be revisited when the copies are seen to drift.

### 3. finanzBuddy's palette is adjusted in two tokens

| Token | Old | New | Verified contrast |
|---|---|---|---|
| `--color-primary-soft-surface` | `#F7FBF9` | `#EAF5F1` | primary 4.52:1, primary dark 6.18:1, muted 5.16:1, control border 3.60:1 |
| `--color-text-strong`, `--color-ink` | `#172B4D` | `#1E2A4A` | 14.14:1 on white |

Shadows take the same navy (`30 42 74`). The new surface equals the success surface, as the active navigation entry already does today; a success message always has text, so its meaning does not depend on the color. A stronger tint such as `#E4F2ED` was rejected, because primary text on it reaches only 4.37:1. Where finanzBuddy uses success colors for something that is no success, such as active navigation, the selected row, and the current page, it changes to the accent tokens.

### 4. Page headings are one line

Title at the left, main action at the right. The descriptions under finanzBuddy's titles repeat the title and are removed. Text stays where it tells the user something the page does not show. Uploading keeps a labeled button, because it is the page's main action.

### 5. finanzBuddy's privacy sentence moves out of the shell

The shell has no footer. The upload page already has a card "Your documents stay private", which is where the question arises, so the sentence appears there once and no longer on every page. This changes a requirement of finanzBuddy's `workspace-shell-ui`, which its own change modifies.

*Alternative:* the sentence at the foot of the sidebar. Rejected: it does not fit the collapsed sidebar or the narrow strip. voiceBuddy's footer and sidebar slogans carry no information and are removed.

### 6. Dense data stays dense

Rows of 56 to 68 px, 11 to 12 px metadata, and contained horizontal scrolling remain. Only controls grow: filters and selects to 46 px, icon buttons and page controls to 44 px. The history filters may take a second row for it.

### 7. The detail panel stays at the side

calendarBuddy uses centered dialogs below 1200 px, but in finanzBuddy the list must stay visible while transactions are compared. The panel keeps its position, width, and behavior and takes the shared header, close button, fields, and actions.

### 8. The narrow strip must hold four destinations

calendarBuddy has two links beside its full brand. finanzBuddy has four: 24 px padding, four links of 44 px with 4 px gaps, sign-out, and gaps need about 270 px, which leaves too little for the name at 360 px. There the brand is reduced to its 38 px mark, and the strip needs about 310 px. A product with more than four destinations needs a new pattern in the shared reference.

### 9. Order with the running changes

- voiceBuddy's `add-server-speech` rewrites the section Voice model of the settings page. voiceBuddy's part of this change preferably starts after it is merged.
- `add-single-sign-on` modifies the same requirement, "Product UIs share one component anatomy". Task 1.2 has already changed its reference to calendarBuddy. An archived delta replaces the whole requirement, so the change that is archived second would silently undo the first. The second one therefore takes over the text of the first: calendarBuddy as reference, and authBuddy's UI as a further follower and only user of the authentication layout. Its design decision 6 also changes to the calendarBuddy anatomy.
- In each repository, this change and `adopt-single-sign-on` both edit the shell. They run one after the other, in either order.

## Risks / Trade-offs

- [Moving sign-out and removing the breadcrumb confuses users] → The brand and the marked navigation entry say where the user is; sign-out keeps its name for assistive technology, and the release notes mention the move.
- [A page below a navigation entry, such as document details, loses its place without a breadcrumb] → Its parent stays marked in the navigation, and the page keeps its back action.
- [Restyling finanzBuddy breaks behavior] → Class names may change, but routes, roles, and accessible names stay unless a control becomes an icon button; the existing tests are changed only where this design changes the interface.
- [Larger controls push data down] → Without top bar, description, and footer, about 130 px are gained above and below the data.
- [Copies drift apart again] → The contract requires recorded deviations, and the final task compares the products side by side.

## Migration Plan

1. Release calendarBuddy's reference.
2. Release finanzBuddy and voiceBuddy independently and set their versions in the installation.
3. Archive this change after the comparison of all products.

Each product can be set back to its previous version alone, because no data, API, or contract between the services changes.
