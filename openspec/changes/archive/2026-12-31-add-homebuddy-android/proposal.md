# Proposal

## Why

The family uses homeBuddy mostly on an old tablet (SM-T230NZ, Android 8.0). There it runs in a browser that needs a hidden flag, a file written over adb with the computer's address and the server's key, and a new file whenever either of them changes. The browser also shows its own controls, lets the screen turn off, and does not come back after a restart. An app of our own removes these workarounds and turns the tablet into a family board, starting with the calendar and its voice control.

## What Changes

- **New Android app "homeBuddy"** in a new repository `androidBuddy/`. It shows calendarBuddy's own pages in the tablet's web engine, so every calendar function is available from the first version, and new ones appear without an app update. It does not reimplement screens.
- **No setup of the network or of certificates on the tablet.** The app knows the address of the homeBuddy computer and trusts homeBuddy's own certificate authority, for homeBuddy's names only. No DNS entry, screen lock, or installed CA is needed. The address can be changed in the app.
- **Voice control as in the browser.** The existing voice button works in the app in both modes, with the same confirmations. A conversation starts by pressing the button.
- **Family board.** The app fills the screen, keeps it on while the tablet is charging, starts after a restart of the tablet, and recovers by itself when homeBuddy was not reachable. Other apps stay reachable with the usual gestures.
- **The open calendar keeps itself current.** Today an appointment added on a phone does not appear on another open page until somebody uses that page. calendarBuddy's page will read its data again about once a minute while it is visible, on every device.
- **Delivery rules cover a repository without containers.** The app is built on the homeBuddy computer, because it contains the CA certificate of that installation.

## Capabilities

### New Capabilities

- `homebuddy-android`: The contract between the Android app and the services: which pages it shows, how it finds and trusts homeBuddy, sign-in, microphone, behavior as a family board, and what products must provide for it.

### Modified Capabilities

- `homebuddy-delivery`: Image and Compose checks apply to repositories that deploy containers; the Android app is checked, versioned, and built without publishing an installable file.

Voice, sign-in, identity, and edge contracts are used unchanged.

## Coordinated per-service changes

The per-service changes are created in their repositories as the first task of this change; the links resolve from then on.

| Order | Repository | Change | Delivers |
|---|---|---|---|
| 1 | calendarBuddy | [`refresh-open-calendar`](../../../../calendarBuddy/openspec/changes/archive/2026-12-31-refresh-open-calendar/proposal.md) | The visible calendar reads its data again by itself |
| 1 | androidBuddy (new) | [`add-android-app`](../../../../androidBuddy/openspec/changes/archive/2026-12-31-add-android-app/proposal.md) | The app, its build and install script, CI, and releases |
| 2 | root | this change | Manifest, documentation, delivery contract, verification on the tablet |

authBuddy, voiceBuddy, and finanzBuddy are not changed.

**Rollout order:** calendarBuddy and androidBuddy do not depend on each other and may be finished in any order. The root change is merged after androidBuddy's `main` exists on GitHub, because the root scripts and CI clone every repository in the manifest. The tablet's browser setup stays in place until the app has passed its verification.

## Non-goals

- Native calendar screens or a native voice dialog.
- A wake word or listening outside a conversation.
- Use without a connection to the homeBuddy computer, or outside the home network.
- Locking the tablet to the app (kiosk mode).
- finanzBuddy in the app; it is a later change. Its links open in the browser.
- Notifications, home screen widgets, distribution through a store, automatic app updates, and iOS.

## Impact

- **androidBuddy:** everything. The owner creates the empty GitHub repository `RtCryo/androidBuddy`.
- **calendarBuddy:** the UI's data loading and its tests. API and database are unchanged; each visible page sends a few more small requests per minute.
- **Root:** `repos.txt`, `.gitignore`, `README.md`, `AGENTS.md`, `CLAUDE.md`, `docs/ARCHITECTURE.md`, and the bootstrap parity test, which expects an `.env.example` in every repository.
- **homeBuddy computer:** the Android SDK has to be downloaded once for building; adb is already there.
- **Tablet:** one more app. It has about 340 MB of free storage, so the app has to be small. The family signs in once in the app.
- **Operator:** a new CA means building and installing the app again. A new server certificate from the same CA needs nothing on the tablet.
