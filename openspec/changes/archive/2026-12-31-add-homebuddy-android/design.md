# Design

## Context

See proposal.md for the motivation and `specs/` for the requirements. What shapes the approach:

- **Tablet, read over adb on 2026-12-31:** SM-T230NZ, Android 8.0.0 (API 26), 32-bit ARM only, 3 GB of memory, about 340 MB of free storage, no lock screen, automatic rotation on. The screen has 800 × 1280 px at 213 dpi, about 600 × 960 dp. calendarBuddy therefore shows its narrow layout (680 px or less) upright and the medium one across.
- **Web engine:** Android System WebView 138, updated separately from the system. To our knowledge 138 is the last version for Android 8, so it will not get newer web features or security fixes.
- **Network:** the router does not know homeBuddy's names, and the computer's address comes from DHCP. The browser on the tablet works only with a mapping and a pinned server key written over adb. The key was renewed on 2026-12-30, which broke this pin.
- **TLS:** the CA (`secrets/tls/homebuddy-ca.crt`, EC P-256, valid until 2036) is limited to `HOMEBUDDY_DOMAIN` and `localhost`. Server certificates live 397 days and get a new key each time.
- **Pages:** calendarBuddy, authBuddy, and the voice widget are web pages for one browser. The widget needs `getUserMedia`, `AudioContext` with worklets, and for the all-in-one mode WebRTC. calendarBuddy loads its data after the user's own actions and after changes by voice, and at no other time.
- **Root scripts:** `homebuddy init` already skips a repository without `.env.example`. The parity test copies that file for every repository and does not.
- **Build computer:** Windows with JDK 25 and adb. No Android SDK.

## Goals / Non-Goals

**Goals:**

- A small app with little code, whose failure modes are visible and recover without a user.
- No weakening of TLS, sign-in, or the microphone rules compared with the browser.
- Room for further products in the app without a new structure.

**Non-Goals:**

- Support for phones, tablets of other vendors, or newer Android versions is not tested. Nothing excludes them on purpose, except that Android 10 and later does not let an app open itself after a restart.
- No bridge between pages and native code.

## Decisions

### 1. A shell around the web pages

The app is one activity with one WebView that opens `https://calendar.<HOMEBUDDY_DOMAIN>/`. The owner chose this over native screens.

- *Native calendar with the voice widget in a WebView:* could respond faster on this tablet, but every calendar feature would have to be built and specified twice.
- *Fully native:* would also duplicate the voice dialog, whose rules for reviews, echoes, and interruptions took several changes to get right.
- *Installed web app (PWA):* still needs the browser's flag for address and certificate, and gives no control over screen or start.

The cost is that the app is only as smooth as the pages are in WebView 138. Task 3.1 measures this before the rest is built.

### 2. Kotlin with platform views and one library

Kotlin, the Android framework's own views, and `androidx.webkit`. No Compose, no dependency injection, no network library: there are two small native screens, and storage on the tablet is short. `minSdk` is 26. Release builds are shrunk with R8. Versions of Gradle, the Android plugin, and the SDK are the current stable ones when the work starts, pinned, and kept up to date by Renovate as in the other repositories.

### 3. Names are resolved by a small proxy inside the app

WebView offers no way to map names to an address. The app starts a proxy on `127.0.0.1` with a random port and sets it through `ProxyController`, with a reversed bypass list, so that only `*.<HOMEBUDDY_DOMAIN>` goes through it. The proxy accepts only `CONNECT` to a name under this domain and port 443, and opens a connection to the configured address. It passes bytes on and never sees decrypted content: TLS stays between WebView and Traefik, with the real name and the real certificate check. All other traffic, such as weather requests and WebRTC to OpenAI, goes out directly.

Other apps on the tablet could use this proxy too, but only to reach a port of the homeBuddy computer that they can reach anyway.

- *DNS in the router:* this router has no such entries.
- *Intercepting requests (`shouldInterceptRequest`):* gets no request bodies, so saving would fail.
- *Opening the address itself (`https://192.168…`):* Traefik routes by name, and cookies, the certificate, and sign-in depend on it.
- *A VPN service:* affects the whole device and shows a permanent notification.

### 4. The CA is built into the app

Android's network security configuration takes the CA certificate as a resource and trusts it only for `HOMEBUDDY_DOMAIN` and its subdomains. Android then checks chain, name, and dates itself. Every other name uses the system's CAs, and unencrypted traffic is off. `onReceivedSslError` always cancels.

A renewed server certificate needs nothing on the tablet. A new CA needs a new build, which is rare: the CA is valid for ten years and is replaced only when the domain changes. The certificate is public; the app contains no key.

- *Accepting a pinned certificate in `onReceivedSslError`:* moves the check into our code, and a mistake there silently disables TLS.
- *Loading the CA at run time, so that one released file fits every installation:* Android's configuration cannot be changed at run time, which leads back to the previous alternative.

### 5. Built on the homeBuddy computer

`androidBuddy/scripts/install.ps1` (Windows PowerShell 5.1 and PowerShell 7) reads the root `.env` and `secrets/tls/homebuddy-ca.crt`, takes this computer's address in the home network as a parameter or proposes it, builds the release variant, and installs it with `adb install -r`. It refuses to build without the CA, and refuses to choose when several devices are connected. It creates the signing key once in `androidBuddy/secrets/`, which Git ignores. When that key is lost, the app must be removed and installed again, and the family signs in once more.

The address given at build time is only the initial value. The app stores an address entered on the tablet separately, and an update does not replace it.

CI builds with a CA made in the run, so the same build path is tested without the installation's files. A GitHub Release holds the notes only.

### 6. Rules for addresses in one place

One function decides about every navigation and new window:

| Address | Result |
|---|---|
| `https` on `calendar.`, `auth.`, or `voice.` under the domain | opens in the app |
| any other `https` address, `finanz.` and `monitoring.` included | is passed to the device's browser, only after a tap of the user |
| anything else (`http`, `file`, `intent`, …) | ignored |

Links with `target="_blank"` are handled the same way and use the one WebView, so that back returns to the calendar. The product hosts that may be shown and those that may use the microphone are two lists; finanzBuddy later adds itself to the first one. File and content access of the WebView and its debugging in release builds are off.

### 7. Microphone

The WebView's permission request is granted only for audio, and only when its origin is a host on the microphone list (today `calendar.`), after Android's own permission has been given. The page keeps deciding when to ask, because `getUserMedia` runs only after the button was pressed. When the app leaves the foreground it pauses the WebView; the page becomes hidden, and the widget already ends the conversation then.

### 8. Sign-in

Cookies and storage stay in WebView's own profile, which belongs to the app. authBuddy's redirects run in the same WebView, so the flow is that of a browser. The app writes cookies to disk when it goes to the background and after each finished page, so that a power cut does not sign the family out. Backups are off. A sign-in ends at the latest after 90 days, as everywhere; the board then shows the sign-in page.

### 9. Board

- Immersive full screen; a swipe shows the system bars for a moment. With hidden system bars, Android 8 may not resize the window for the keyboard, so the app applies the keyboard's height itself.
- The window keeps the screen on only while Android reports a power source, updated when the cable is plugged or unplugged.
- Without a touch for Android's screen timeout (at least one minute), a charging app lays an almost black shade over itself and lowers the window's brightness. A screen that is really off reports no touches on this tablet, so dimming is what allows waking by touch. The gesture that wakes it is not passed on. An active recording holds it back, because a conversation needs no touch. The owner asked for this after using the app.
- A receiver for the finished start of the device opens the activity. The tablet has no screen lock, so nothing stands in front of it.
- Rotation is handled without recreating the activity.

### 10. Failures

Before the app itself loads a page, it checks that homeBuddy answers and can be verified, because the web engine may otherwise show a cached page. Errors of this check and of the main page, and only those, lead to the app's own screen with the reason, the address, "Try again", and "Change address". Certificate errors have their own text and no way to continue. While that screen is visible, the app tests the connection every 10 seconds and loads the page that was wanted when it answers. Failed requests of an open page are left to the page. When the WebView's process ends, the app creates a new WebView and opens the calendar.

### 11. The calendar page refreshes itself

calendarBuddy's page repeats, about every 60 seconds while it is visible and once when it becomes visible again, the silent reload it already uses after changes by voice. That one keeps dialogs and input. A failed refresh must not replace the calendar with an error, which the present function does. This belongs in calendarBuddy because every open browser has the same gap.

- *Reloading the page from the app:* would lose the shown period or an open editor, and help only the tablet.
- *Pushing changes from the server:* shows changes at once, but needs a permanent connection through the proxy and Traefik. A minute is enough for a family calendar.

## Risks / Trade-offs

- [The pages are slow in WebView on this tablet] → Measure first (task 3.1) and compare with the browser in use. If it is clearly worse than the browser, stop and let the owner decide again about native screens.
- [WebView 138 stays without security fixes] → The app opens only homeBuddy's hosts, over verified TLS. The pages load no third-party scripts.
- [A later page or library needs a newer engine] → `homebuddy-android` names version 138 as a floor for the products. calendarBuddy, voiceBuddy, and authBuddy are checked on the tablet after larger updates.
- [The microphone sounds different in WebView than in the browser; the composed mode runs without echo cancellation and depends on levels] → Test both modes on the tablet in task 3.1, before the board functions are built.
- [Reversed bypass or proxy settings are not supported by the installed WebView] → Checked at the start of the app and in task 3.1. Without them the app says so instead of failing without a reason.
- [Screen always on: wear, heat, and battery] → Only while charging, as the owner chose. The closed day already changes its content during the day.
- [Samsung's battery management stops the start after a reboot] → Tested with a real restart; the setting to exempt the app is documented if it is needed.
- [The computer's address changes] → The app shows its error screen, where the address can be changed. The README recommends a fixed address in the router.
- [More requests to calendar-api] → About three small requests per minute and visible page. Hidden pages send none.

## Migration Plan

1. Release calendarBuddy with the refreshing page, and set its version in the installation.
2. Build and install the app on the tablet. The browser with its flag file stays as it is.
3. Verify on the tablet, then merge the root change.
4. When the owner agrees, remove the browser's flag file and its flag.

**Rollback:** uninstall the app and use the browser as before. calendarBuddy can go back to its previous version independently. Removing androidBuddy from `repos.txt` has no effect on the running stack.
