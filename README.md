# homeBuddy

homeBuddy is a family of household services that share one family account. This root repository is the workspace: it holds cross-service specifications, shared infrastructure, and scripts. Each service, and the Android app, is its own Git repository, cloned into a folder next to these files and ignored by this repository.

| Service | Purpose | Folder |
|---|---|---|
| authBuddy | Shared homeBuddy accounts, sign-in, token issuance | `authBuddy/` |
| finanzBuddy | Bank statements, transactions, tags | `finanzBuddy/` |
| calendarBuddy | Family calendar with members and appointments | `calendarBuddy/` |
| voiceBuddy | Voice control of the other services, and its settings | `voiceBuddy/` |
| androidBuddy | Android app that shows homeBuddy's pages on a tablet | `androidBuddy/` |

The list of repositories, their URLs, and branches lives in [`repos.txt`](repos.txt).

## Getting started

```bash
git clone <homeBuddy root URL> homeBuddy
cd homeBuddy
scripts/homebuddy.sh up
```

`up` clones the service repositories itself (see [Running homeBuddy](#running-homebuddy)). To manage the repositories on their own, use the repository scripts.

There are two equivalent scripts with the same commands and behavior; use whichever fits your shell:

| Script | Run it from | Example |
|---|---|---|
| [`scripts/repos.sh`](scripts/repos.sh) | bash: Linux, macOS, Git Bash, CI | `scripts/repos.sh status` |
| [`scripts/repos.ps1`](scripts/repos.ps1) | Windows PowerShell 5.1 or PowerShell 7 | `./scripts/repos.ps1 status` |

From PowerShell you can also run the bash version with `bash scripts/repos.sh status`. Commands:

| Command | Effect |
|---|---|
| `clone` (default) | Clone every missing repository from `repos.txt`; present ones are left alone |
| `pull` | Fast-forward every repository that has no local changes and an `origin` remote |
| `status` | Show branch, changed files, and ahead/behind for every repository |

The scripts never commit, push, or reset. Commit and push inside each service folder as usual.

On Windows, keep the workspace in a short path (for example `D:/repo/homeBuddy`) or enable `git config --global core.longpaths true`; some service files have deep paths that exceed the 260-character limit under long parent folders.

## Where things are specified

- **Root [`openspec/`](openspec/)**: contracts between services (identity token, network and routing, shared UI rules) and umbrella changes that coordinate several services.
- **`<service>/openspec/`**: behavior inside that service.

See [`AGENTS.md`](AGENTS.md) for the full rule and [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the system map and host ports.

## Running homeBuddy

One Compose project, `homebuddy`, runs every service together with the edge (Traefik), monitoring, logging, and tracing. You need Git and a running Docker engine with Compose 2.20 or later (on Windows: Rancher Desktop with the dockerd (moby) engine). Everything else, including OpenSSL, runs in containers.

**Fresh installations only.** The central stack creates new, empty volumes and migrates nothing from the earlier per-service stacks. Their volumes stay on disk, unused, so the applications start without the earlier data, user accounts included. Do not move an installation whose data you still need. To carry over the accounts only, follow authBuddy's [legacy import runbook](https://github.com/RtCryo/authBuddy/blob/main/docs/MIGRATION.md) before the first `up`.

```bash
scripts/homebuddy.sh up          # bash
```

```powershell
./scripts/homebuddy.ps1 up       # Windows PowerShell 5.1 or PowerShell 7
```

`up` prepares the machine and starts everything. It can be repeated at any time; what already exists is kept:

1. Clones the missing service repositories from `repos.txt`.
2. Creates each missing `.env` (root and every service) from its `.env.example`, with random secrets. Later it only appends keys that are new in an example; it never changes an existing value, and it warns about known placeholder passwords.
3. Creates the authBuddy signing key and the local certificate authority with its server certificate (`secrets/tls/`) when they are missing.
4. Creates the shared internal Docker networks.
5. Starts the containers and waits until they are healthy, then prints the addresses and what other devices need.

| Command | Effect |
|---|---|
| `init` | Prepare the machine (steps 1 to 4) without starting containers |
| `up` | `init`, then start the released images pinned in each service's `.env` |
| `up --build` | `init`, then build every application component from the service working trees and start those |
| `down` | Stop and remove the containers; data volumes, networks, and secrets stay |
| `status` | State and health of every container, and the addresses |

Plain `up` after `up --build` goes back to the released images.

| Address | Opens |
|---|---|
| `https://finanz.<HOMEBUDDY_DOMAIN>/` | finanzBuddy |
| `https://calendar.<HOMEBUDDY_DOMAIN>/` | calendarBuddy |
| `https://voice.<HOMEBUDDY_DOMAIN>/` | voiceBuddy settings and usage |
| `https://auth.<HOMEBUDDY_DOMAIN>/` | Signing in, creating an account, signing out of everything |
| `https://monitoring.<HOMEBUDDY_DOMAIN>/` | Grafana |

`HOMEBUDDY_DOMAIN` is set in the root `.env` and defaults to `homebuddy.home.arpa`. On the host itself `https://finanz.localhost/`, `https://calendar.localhost/`, `https://voice.localhost/`, `https://auth.localhost/`, and `https://monitoring.localhost/` work without any DNS entry.

Only Traefik publishes ports (80, which redirects, and 443). APIs, databases, Kafka, and the object storage have no host port; reach them inside their containers:

```bash
docker exec -it finanzbuddy-postgres psql -U finanzbuddy -d finanzbuddy      # also: calendarbuddy, authbuddy
docker exec -it finanzbuddy-kafka /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --list
```

The database user and name are the ones in the service's `.env`; the commands above use the defaults. In Git Bash, prefix commands that pass a container path with `MSYS_NO_PATHCONV=1`.

### Trust the homeBuddy CA

HTTPS uses a certificate from a certificate authority that `init` creates on this machine. Install `secrets/tls/homebuddy-ca.crt` on every device that opens homeBuddy, before the first visit. The CA is name-constrained: it can only issue certificates for `HOMEBUDDY_DOMAIN` and `localhost`, so trusting it does not let its key impersonate other sites. Never copy `ca.key` anywhere.

- **Windows:** run `certutil -user -addstore Root secrets\tls\homebuddy-ca.crt` and confirm the dialog. Chrome and Edge use this store. Firefox keeps its own: import the file under Settings, Privacy & Security, Certificates, View Certificates, Authorities.
- **Android:** copy the file to the device, then open Settings, search for "CA certificate", and install it as a CA certificate. The menu names differ between vendors. Android warns that the network may be monitored; that warning applies to every user-installed CA.
- **iOS and iPadOS:** send the file to the device (AirDrop or mail) and open it. Install the downloaded profile under Settings, then enable full trust under Settings, General, About, Certificate Trust Settings.

Changing `HOMEBUDDY_DOMAIN` to a name outside the CA's constraints creates a new CA, and every device has to install it again. `init` says so when it happens.

### Open homeBuddy from other devices

1. **DNS.** Other devices must resolve the five host names to this computer. `up` prints the lines to add, for example `192.168.1.20 finanz.homebuddy.home.arpa calendar.homebuddy.home.arpa voice.homebuddy.home.arpa auth.homebuddy.home.arpa monitoring.homebuddy.home.arpa`. Add them to your router's DNS or run a local DNS server; not every router can add its own names. On a computer you can use the hosts file instead (`C:\Windows\System32\drivers\etc\hosts`, edited as administrator, or `/etc/hosts`). Give this computer a fixed address in the router so the entries stay right.
2. **Windows firewall.** Set your home network to **Private** (Settings, Network & internet, the connection's properties), then run once in PowerShell as administrator:

   ```powershell
   New-NetFirewallRule -DisplayName "homeBuddy" -Direction Inbound -Action Allow -Protocol TCP -LocalPort 80,443 -Profile Private -RemoteAddress LocalSubnet
   ```

   If Windows already asked whether to allow Rancher Desktop's `host-switch` and you allowed it on public networks, remove that rule: it is wider than this one.
3. **Rancher Desktop** needs no setting: it listens for published ports on all addresses of this computer (`Get-NetTCPConnection -State Listen -LocalPort 443` shows `host-switch` on `::`).
4. To use homeBuddy on this computer only, set `HOMEBUDDY_BIND_ADDRESS=127.0.0.1` in the root `.env` and run `up` again.

**Never forward ports 80 or 443 on your router, and never open this computer to inbound connections over IPv6.** homeBuddy is built for the home network. Traefik refuses source addresses outside private ranges, but behind Rancher Desktop it does not see real source addresses: every connection arrives from an internal address of Rancher Desktop (`192.168.127.1` for connections to this computer's network address). There that check cannot stop anyone, so the router and the Windows firewall are the only protection. For the same reason the per-client rate limits, including the stricter one for sign-in, are shared by all devices on such a host.

### Android app

On a tablet that hangs on the wall as the family board, install the app instead of using a browser. Such a device needs **neither the DNS entries nor the CA** described above: the app is built on this computer for this installation and knows the computer's address and the CA itself. It does need the Windows firewall rule, so that it can reach this computer.

Connect the tablet by USB with USB debugging on, and run in Windows PowerShell 5.1 or PowerShell 7:

```powershell
./androidBuddy/scripts/install.ps1
```

The build tools it needs, updates, a new CA, and the signing key are described in [androidBuddy's README](androidBuddy/README.md). Run the script again after `init` has made a new CA.

### Sign in once

`https://auth.<HOMEBUDDY_DOMAIN>/` is the only place to sign in to homeBuddy. Every product sends the browser there, and the browser comes straight back when it is signed in already.

- **Before updating from a version without this page,** add `auth.<HOMEBUDDY_DOMAIN>` to the DNS of every other device, as described above. Without it a device cannot sign in. `up` renews the server certificate with the same CA, so no device installs anything.
- **How long it lasts.** A browser stays signed in until it has not been used for 30 days, and for at most 90 days.
- **Signing out** in one product, or on the page above, applies to all products in that browser. Products that are already open follow within 15 minutes. Other devices stay signed in. On a shared computer, sign out when you leave: one sign-in opens every product.
- **Versions.** authBuddy 3.0.0 works only with version 3.0.0 or later of finanzBuddy, calendarBuddy, and voiceBuddy. To set a product back to an earlier version, set authBuddy back to 2.2.0 first.
- **Two groups of names.** The names under `.localhost` and those under `HOMEBUDDY_DOMAIN` have separate sign-ins.
- **Password managers** have saved the password for the products' addresses and may not offer it at the new one. Look it up there once and save it again.
- **Grafana** keeps its own administrator sign-in.

### Voice control

The calendar pages have a voice button. Voice control needs an internet connection for the AI provider and runs in one of two modes, selected in the voice settings:

| | All in one (OpenAI, default) | Composed (Claude) |
|---|---|---|
| Signs in with | API key of an OpenAI account with billing | Token of your own Claude subscription |
| Costs | Billed by use | Uses the limits of the subscription; not billed per token |
| Turns speech into text | OpenAI | The homeBuddy computer (Parakeet) |
| Understands and answers | OpenAI | Claude |
| Speaks | OpenAI | The homeBuddy computer (Pokka) |
| Receives the audio | OpenAI | Nobody outside your home: it passes through homeBuddy containers in memory only |
| Receives the text and looked-up data | OpenAI | Anthropic |

**New appointments.** An appointment that you create by voice is first shown in a window with its title, date and time, participants, and, if it has them, repetition, location, and notes. The assistant asks you to confirm the details. It is saved when you say yes, press **Confirm**, or give **no answer for 15 seconds** of silence; the window counts the seconds down. So if you do nothing, it is saved. To stop that, press **Cancel** or Escape, or say no; with Claude, a plain yes or no counts at once. To change something, say what is wrong, and the window shows the corrected appointment. Once you have said anything, time no longer saves it: only **Confirm** or a yes does. If the assistant could not understand you, it asks once whether to save. A very quiet or short word can still be missed, so press **Cancel** when it matters. Deletions, changes of a whole series, and removals of family members are never saved by voice or by time: they need a press on **Confirm**, and are discarded after 60 seconds.

The steps below set up the all-in-one mode. For the composed mode, do steps 2 and 3, then follow "Composed mode with Claude".

1. **Project and key.** In the OpenAI dashboard, create a project for homeBuddy, set a monthly spend limit for it, and create an API key in it. A restricted key also needs read access to models (`api.model.read`), which the key test uses, and access to the Realtime API. The limit at OpenAI is the one that holds: voiceBuddy's own daily limit relies on what browsers report.
2. **DNS.** Add `voice.<HOMEBUDDY_DOMAIN>` for every other device, as described above. An installation that already runs gets a new server certificate from `up`, signed by the same CA, so no device has to install anything again.
3. **Sign in again.** Tokens issued before the authBuddy update do not name voiceBuddy. Sign out of each product and in again.
4. **Settings.** Open `https://voice.<HOMEBUDDY_DOMAIN>/` and sign in with the family account. Under **Voice model**, enter the API key below the model, save it, and run the test. **Conversation** holds the language and the timeouts, **Products** the tools that can be controlled, and **Costs** the usage, the daily limit, and the prices. The switch under **Voice model** hides the button everywhere.

**Composed mode with Claude.**

- **Personal use only.** The subscription is yours, and Anthropic's [terms](https://code.claude.com/docs/en/legal-and-compliance) do not allow using it on behalf of other people. Use this mode only on a server that is personal to you.
- **Token.** On a computer with [Claude Code](https://code.claude.com/docs/en/setup), run `claude setup-token` and approve it in the browser. In the voice settings, select the composed mode, enter the token below the model, save it, run the test, and save the mode. The token is valid for one year; do not share or commit it.
- **Speech on the homeBuddy computer.** Devices only record and play, so any current browser will do, an older tablet included. The service `voicebuddy-speech` needs about 1.4 GiB of memory, up to six processor threads while someone talks, about 2 GB of disk for its image, and on x86 a processor with AVX2. While the computer is busy with something else, such as a game, it recognizes and speaks later, and a conversation that waits more than a few seconds ends with "The homeBuddy computer is too slow at the moment". See voiceBuddy's [speech service](voiceBuddy/docs/server-speech.md).
- **Voice and language.** Under **Voice model**, choose the voice, its temperature, and its speed, and listen to a sample. The service knows English, Russian, Ukrainian, German, and French. "Automatic" means the language of the browser; to speak another one, set the language under **Conversation**.
- **Limits.** At most three conversations run at the same time. The amounts in the settings are what the API would charge; they still count against the daily limit. How Anthropic may use your conversations follows the privacy settings of your claude.ai account.

**Privacy.** While a conversation runs, the data in the table above go to the selected provider, including the answers of the tools the assistant uses, such as appointment titles and family members' names. In the all-in-one mode the audio goes from the browser directly to OpenAI. In the composed mode the audio and the text pass through homeBuddy containers, in memory only, and the audio never leaves your home. The button names the recipients and asks for agreement before the first conversation in each browser, and again when a setting adds a recipient. homeBuddy stores no audio and no transcript, and logs neither; voiceBuddy keeps only usage and cost. The API key or token is stored encrypted and never returned to a browser. finanzBuddy has no voice control, and its pages may not use the microphone.

### Logs, metrics, and traces

Sign in to Grafana as `admin` with `GRAFANA_ADMIN_PASSWORD` from the root `.env`. The homeBuddy overview opens first and each service has its own folder.

Loki (`homebuddy-loki`) stores the logs and Alloy (`homebuddy-alloy`) collects stdout and stderr of every `homebuddy-`, `authbuddy-`, `finanzbuddy-`, `calendarbuddy-`, and `voicebuddy-` container. Alloy has no Docker socket; it reads the Docker API through a read-only proxy. Read the logs in Grafana: open **homeBuddy Logs** from the overview (log volume, error lines, and a log view filterable by service and component), or use **Explore** with the `Loki` datasource and a query such as `{service="calendarbuddy", component="calendar-api"}`. Logs are kept for 15 days in the `loki-data` volume; check its size with:

```bash
docker system df -v | grep homebuddy_loki-data
```

Tempo (`homebuddy-tempo`) stores traces and Alloy receives them from the services on `homebuddy-alloy:4318` over their metrics networks. Read traces in Grafana: open **homeBuddy Traces** from the overview (rate, error rate, and p95 duration of requests and Kafka messages per component, recent error traces, and the slowest recent traces, filterable by service and component), or use **Explore** with the `Tempo` datasource and a TraceQL query such as `{resource.service.name="calendarbuddy-calendar-api" && status=error}`. A span's logs link opens its service's log lines with the trace id, and a trace id in a log line links back to the trace.

Every request is traced by default. To lower a component's sampling probability, set its variable in that service's `.env` (for example `CALENDAR_API_TRACING_SAMPLING_PROBABILITY=0.2`; `0` turns tracing off for requests that start there) and run `up` again. Traces are kept for 15 days in the `tempo-data` volume; check its size with:

```bash
docker system df -v | grep homebuddy_tempo-data
```

### If `up` fails

- The messages above the last line come from Docker Compose or the failing step. `scripts/homebuddy.sh status` shows which container is unhealthy; `docker logs <container>` shows why.
- `Network ... does not have the subnet ... and has ... containers attached` means a network from an earlier setup is still in use. Run `scripts/homebuddy.sh down`, then `up` again.
- `Could not create the network ... with the subnet ...` means another Docker network uses the fixed range of an identity network (`172.16.101.0/24` to `172.16.104.0/24`). Find it with `docker network ls` and `docker network inspect`, remove it, and run `up` again.
- `all predefined address pools have been fully subnetted` means Docker has no free address range for another network. Remove networks you no longer use (`docker network ls`, `docker network rm`), or enlarge `default-address-pools` in the engine configuration.

### Google Calendar

Optional: the family's appointments are the same in homeBuddy and in the main calendar of one Google account, so that
"Hey Google" and phones can add and show them. **Use a Google account of its own for homeBuddy**, not a personal one:
everything in its main calendar is shown to the family. No other calendar is read. Participants stay in homeBuddy;
Google shows the appointments without them. Do this once on a computer, signed in to that Google account:

1. At [console.cloud.google.com](https://console.cloud.google.com/), create a project.
2. Under **APIs & Services → Library**, enable the **Google Calendar API**.
3. Under **Google Auth Platform**, set up the app. As audience, choose **External** (**Internal** needs Google Workspace),
   and under **Audience** press **Publish app** so that it is "In production". In "Testing", Google ends the access
   after 7 days. An unverified app shows a warning when you sign in; continue with **Advanced**.
4. Under **Clients**, create a client of the type **Web application** with the redirect URI
   `https://calendar.homebuddy.home.arpa/google/callback` (with your `HOMEBUDDY_DOMAIN`).
5. Put `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` of the client into `calendarBuddy/.env`, and run
   `scripts/homebuddy.ps1 up` (or `.sh`).
6. Open the calendar's **Settings** in a browser (not in the tablet app), switch on **Synchronize with Google
   Calendar**, and connect the account. The first synchronization brings both sides together.
7. To use it on a phone, add the account there, or share its calendar with your own Google account.

What the synchronization does with the data is described in the [privacy policy](docs/PRIVACY.md).

## Delivery and releases

Every repository, this one included, is checked by one GitHub Actions workflow (`ci.yml`) on pull requests to `main` and pushes to `main`. Its last job, `ci`, is the only check that branch protection requires; it reports on every change and passes when every job the change selected passed. Specified in the root capability [`homebuddy-delivery`](openspec/specs/homebuddy-delivery/spec.md).

- **Conventional Commits titles.** Pull requests are squash-merged and the pull-request title becomes the commit on `main`, so the title must read `type(scope): summary` with one of `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `build`, `ci`, `chore`, or `revert`; `!` marks a breaking change (`feat!: drop the legacy login endpoint`). A check blocks other titles.
- **Release pull requests.** In each repository but this one, release-please keeps one open pull request that proposes the next version (`fix` and `perf` raise the patch version, `feat` the minor, `!` the major) and its `CHANGELOG.md` entries. Merging it creates the tag `vX.Y.Z` and a GitHub Release, and publishes every deployable image of that repository (androidBuddy has none: the app is built by each installation, so its releases carry notes only) to `ghcr.io/rtcryo/<service>-<component>` with the tags `X.Y.Z` and `X.Y`. The release notes list each image with its digest. The root repository has no releases.
- **Deploying a version.** The Compose files use the released images, pinned by a version variable per service: `AUTHBUDDY_VERSION`, `FINANZBUDDY_VERSION`, `CALENDARBUDDY_VERSION`, `VOICEBUDDY_VERSION`. Set it in the service's `.env` (`.env.example` names the latest release) and run `scripts/homebuddy.sh up`, which pulls the images and recreates only the changed containers. No registry login is needed because the packages are public. `init` never changes an existing value, so a new release does not move your versions by itself.
- **Rolling back.** Set the variable to the previous released version and run `up` again. If a release added a database migration, roll the migration back first (see the service README). This works between releases made for the central stack. A release made before the move to the central stack cannot run in it: its UI listens on port 80, and the central stack expects 8080. To go back across that boundary, run `scripts/homebuddy.sh down`, check out the previous commits of the four repositories, and start the earlier stacks; their volumes are unchanged, and data entered in the central stack stays in its own volumes.
- **Local development.** `scripts/homebuddy.sh up --build` builds every component from the working trees and tags the images `<service>-<component>:dev`; the version variables are still required but never pull an image for those components.
- **Verifying an image.** `gh attestation verify oci://ghcr.io/rtcryo/<service>-<component>:X.Y.Z --owner RtCryo` proves which workflow and commit built it.

Run the script tests locally with `scripts/test/run-repos-tests.sh` (bash) or `./scripts/test/run-repos-tests.ps1` (Windows PowerShell 5.1 or PowerShell 7). They run `clone`, `pull`, and `status` of `repos.sh` or `repos.ps1` against local fixture repositories and compare the output and exit code with `scripts/test/expected/`, so the two scripts cannot drift apart.
