# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service changes.

## 1. Preparation

- [x] 1.1 Propose the per-service changes, each on its own branch: calendarBuddy `publish-shared-ui-reference`, finanzBuddy `adopt-calendar-ui-style`, and voiceBuddy `adopt-calendar-ui-style` (preferably after `add-server-speech` is merged). They reference `homebuddy-ui-family` and specify only service behavior. Verify that `openspec validate <change> --strict` passes in each repository and that the links in proposal.md resolve.
- [x] 1.2 Align `add-single-sign-on` by design decision 9: calendarBuddy as reference in its `homebuddy-ui-family` delta and in its design decision 6. If it is archived first, take its text about authBuddy into this change's delta instead. Verify that `openspec validate --all --strict` passes and that the requirement "Product UIs share one component anatomy" contains the statements of both changes, whichever is archived second.

## 2. calendarBuddy: `publish-shared-ui-reference`

- [x] 2.1 Verify the reference: it defines every shared token, size, state, and pattern of `homebuddy-ui-family` without needing finanzBuddy's document, links to finanzBuddy for the patterns finanzBuddy owns, and matches `ui/src/index.css`.
- [x] 2.2 Verify that calendarBuddy's specs and contributor instructions no longer name finanzBuddy as the anatomy reference, that the app looks the same as before, and that its `ci` check passes.

## 3. finanzBuddy: `adopt-calendar-ui-style`

- [x] 3.1 Verify the shell: no top bar, breadcrumb, or footer; email and sign-out in the sidebar; collapsing survives a reload; "Documents" stays marked on the upload and detail pages; at 360 px all four destinations and sign-out fit in the strip.
- [x] 3.2 Verify the controls on the dashboard, documents, upload, document details, transaction history, and tag rules pages: 46 px fields, even select insets, icon buttons of at least 44 px that name their item, one segmented control for paging, and no text characters used as icons.
- [x] 3.3 Verify that behavior is unchanged: filters, sorting, numbered pages, the detail panel with editing and focus return, upload, and rules work as before, and existing tests differ only where design.md changes the interface.
- [x] 3.4 Verify that the documented pairs of the adjusted palette meet WCAG 2.2 AA, that the privacy statement is on the upload page, that the reference and UI specs match, and that the `ci` check passes.

## 4. voiceBuddy: `adopt-calendar-ui-style`

- [x] 4.1 Verify the shell and controls of the four settings sections the same way, including both voice modes, and that server and widget are unchanged.
- [x] 4.2 Verify that its reference links to calendarBuddy and records only the plum palette, its own patterns, and justified deviations, and that the `ci` check passes.

## 5. Verification of the whole system

- [x] 5.1 With the owner's consent to use Docker, open all three products side by side at 1440, 1024, 768, and 360 px. Verify that brand, navigation, email, sign-out, headings, buttons, fields, selects, and notices match in position, size, and states, that only palette and brand mark differ, and that no page scrolls sideways.
  - Checked with the released 3.0.0 versions in headless Chrome. At 360 px calendarBuddy, with two destinations, shows its full brand, while the other two show the mark, as design decision 8 describes.
  - calendarBuddy's view switch (Month, Week, Agenda) has parts of 52 by 42 px inside its border. It chooses a view and is older than this change; it is left as it is.
- [x] 5.2 Verify in every product by keyboard and with an accessibility check that focus is visible everywhere, that the collapsed sidebar and the strip announce the same names, and that no violation is reported.
- [x] 5.3 Verify the stability of the layout: page through documents and transactions, switch between short and long pages, and load with a slow connection. No control moves away from the pointer.
  - In the installation: heading and sidebar keep their position on all 11 pages. Paging and slow answers were checked in finanzBuddy's own change with its tests and in the browser, because the test account in the installation has no documents.

## 6. Completion

- [x] 6.1 Archive the per-service changes, then this change (if `add-single-sign-on` was archived before it, first take over that change's statements about authBuddy, see 1.2), update the links to their archived paths, and open each pull request after its change is archived, in the order of the Migration Plan. Verify that `openspec validate --all --strict` passes in all affected repositories.
