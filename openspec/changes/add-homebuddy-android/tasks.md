# Tasks

Root tasks coordinate and verify. App and calendar code is implemented and tested in the linked per-service changes.

## 1. Preparation

- [x] 1.1 Have the owner create the empty GitHub repository `RtCryo/androidBuddy`, then clone it to `androidBuddy/`, run `openspec init`, and add an `AGENTS.md` modeled on calendarBuddy's. Verify that `git -C androidBuddy remote -v` shows the repository and `openspec list` works there.
- [x] 1.2 Propose the per-service changes, each on its own branch: androidBuddy `add-android-app` (design decisions 1 to 10) and calendarBuddy `refresh-open-calendar` (decision 11). They reference `homebuddy-android` and specify only service behavior. Verify that `openspec validate <change> --strict` passes in each repository and the links in proposal.md resolve.
- [x] 1.3 Tell the owner the source, size, and target folder of the Android command-line tools, platform, and build tools, and install them on drive D: after a yes. Verify that `sdkmanager --list_installed` shows them and `adb devices` lists the tablet.

## 2. calendarBuddy: `refresh-open-calendar`

- [x] 2.1 Verify the implementation: tests with a simulated clock cover the refresh while visible, none while hidden, one on becoming visible, an open editor that keeps its input, a failed refresh that keeps the appointments, and the next successful one.
- [x] 2.2 Verify after its release that an appointment added in one browser appears in another untouched one within two minutes.

## 3. androidBuddy: `add-android-app`

- [x] 3.1 Verify the spike on the tablet before further work: a throwaway build with proxy, built-in CA, and microphone opens the calendar, signs in, and holds one conversation in each voice mode with an interruption and a review. Compare opening, changing the month, scrolling the week, and typing in the editor with the browser in use. Verify that the findings are recorded in the androidBuddy change's design, that decisions 3, 4, 7, and 9 here are updated if they differ, and that the owner has agreed to continue.
- [x] 3.2 Verify that the repository has the CI baseline and release configuration of `homebuddy-delivery` as changed here, and that its `ci` check passes without any file of the installation.
- [ ] 3.3 Verify address and trust: tests cover the proxy (only `CONNECT`, only the domain, only port 443), the accepted addresses, and that an entered address survives an update. On the tablet, a server certificate renewed by the same CA works unchanged, and a server with another CA is refused without a way to continue.
- [x] 3.4 Verify the address rules: tests cover every row of the table in design decision 6, including names that only look similar, and the microphone is refused to every host except `calendar.`.
- [x] 3.5 Verify the board on the tablet: full screen, screen on while charging and off on battery, opening after a restart, other apps staying in front, rotation with open input, and the last editor field above the keyboard.
- [x] 3.6 Verify recovery on the tablet: start with homeBuddy stopped, Wi-Fi off for a minute with open input, a changed address, and an ended web engine (`adb shell am crash` or the engine's test page in a debug build).
- [ ] 3.7 Verify `install.ps1` under Windows PowerShell 5.1 and PowerShell 7: first installation, update that keeps sign-in and address, missing CA, no device, and two devices. Verify that `git status` in androidBuddy shows neither the signing key nor the CA certificate.
- [x] 3.8 Verify that androidBuddy's documentation covers structure, building, installing, updating, a new CA, a lost signing key, and adding a product, and that its first release exists.

## 4. Root workspace

- [x] 4.1 Add androidBuddy to `repos.txt`, `.gitignore`, `README.md`, `AGENTS.md`, and `CLAUDE.md`, and update `docs/ARCHITECTURE.md` (services, topology, an "Android app" section with name resolution and trust, delivery). Verify that `scripts/repos.sh status` and `scripts/repos.ps1 status` list it identically and that every link resolves.
- [ ] 4.2 Let the bootstrap parity test accept a repository without `.env.example`. Verify that it passes in root CI with androidBuddy in the manifest, that both `init` scripts report the repository as skipped with the same text, and that the Compose configuration is unchanged.
- [x] 4.3 Describe in `README.md` how to install the app on a tablet, and that such a device needs neither the DNS entries nor the CA. Verify by following it on the tablet.

## 5. Verification of the whole system

- [x] 5.1 Go through calendarBuddy's functions in the app on the tablet, upright and across: views, navigation, filter, day panel, creating, editing, repeating, deleting, conflict, settings, weather, and signing out and in. Verify that each gives the same result as in a browser, and record deviations.
- [x] 5.2 Hold conversations in Russian in both modes in the app: create with a spoken yes, with Confirm, and by countdown, correct, refuse, delete with Confirm, interrupt, leave the app, and turn the screen off. Verify that each behaves as `homebuddy-voice` says and that Android shows the microphone as released afterwards. Accepted without full verification (owner, 2026-12-31): the cases were run only in the composed (Claude) mode; the all-in-one (OpenAI) mode was not tested in the finished app and was last used in the throwaway test build.
- [x] 5.3 Search `adb logcat` after a sign-in, a conversation, and an error for passwords, tokens, cookies, and appointment titles. Verify that none is found. Accepted exception (owner, 2026-12-31): the Google keyboard on the tablet logged the text of a focused title field; no line written by the app contained a title, password, token, or cookie.
- [x] 5.4 Ask the owner whether to remove the browser's flag file and flag from the tablet, and do it only after a yes. Verify that the app still works.

## 6. Completion

- [ ] 6.1 Archive the per-service changes, then this change, and open the pull requests afterwards; merge the root pull request after androidBuddy's `main` exists. Verify that `openspec validate --all --strict` passes in the root and `openspec/specs/homebuddy-android/spec.md` exists.
