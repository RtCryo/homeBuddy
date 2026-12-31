# homebuddy-delivery Specification

## Purpose
Defines how every homeBuddy repository is checked, versioned, and released, and how production hosts run released images instead of building from source.

## Requirements

### Requirement: Every service repository runs the CI baseline
Each service repository SHALL run one CI workflow on every pull request to `main` and every push to `main`, and on no other branch trigger. For every component it SHALL check formatting or lint, compile, and run the component's tests. It SHALL run `openspec validate --all --strict` with a pinned OpenSpec version. A repository that deploys containers SHALL also build every deployable Docker image without pushing it and validate its Compose file (`docker compose -f docker-compose.yml config`). Repository-specific checks MAY be added as further jobs of the same workflow. A new service repository SHALL adopt the baseline in its umbrella change.

#### Scenario: A pull request breaks formatting
- **WHEN** a pull request to `main` contains a Java file that violates the repository's formatter rules
- **THEN** the CI workflow fails

#### Scenario: A pull request breaks a Dockerfile
- **WHEN** a pull request changes a component so that its Docker image no longer builds
- **THEN** the CI workflow fails, although every test passes

#### Scenario: A push to a feature branch
- **WHEN** a contributor pushes to a branch other than `main` without opening a pull request
- **THEN** the CI workflow does not run

#### Scenario: Repository without containers
- **WHEN** a pull request to androidBuddy is checked
- **THEN** its lint, tests, build, and OpenSpec validation decide the result, and no image or Compose file is expected

### Requirement: One gate check reports the CI result
The CI workflow of every repository, root included, SHALL report one status check named `ci` on every pull request and every push to `main`, regardless of which files changed. `ci` SHALL succeed only when every job that the change selected succeeded, and SHALL fail when any selected job failed or was cancelled. Jobs not selected for the changed files SHALL count as passed.

#### Scenario: Documentation-only pull request
- **WHEN** a pull request changes only Markdown files outside every component
- **THEN** the component jobs are skipped and `ci` is reported as successful

#### Scenario: One component fails
- **WHEN** a pull request changes two components and the tests of one fail
- **THEN** `ci` is reported as failed

### Requirement: Main is protected and history follows Conventional Commits
In every repository, `main` SHALL accept changes only through pull requests whose `ci` check and pull-request title check succeeded. Pull requests SHALL be merged by squash, with the pull-request title as the commit subject. The pull-request title check SHALL require a Conventional Commits title with one of the types `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `build`, `ci`, `chore`, or `revert`, and SHALL mark a breaking change with `!`. Automated dependency pull requests SHALL use Conventional Commits titles as well.

#### Scenario: Non-conventional title
- **WHEN** a pull request is titled `Update login page`
- **THEN** the title check fails and the pull request cannot be merged

#### Scenario: Dependency update
- **WHEN** Renovate opens a pull request that updates a dependency
- **THEN** its title starts with `chore(deps):` or `fix(deps):` and the title check passes

### Requirement: Each service repository is versioned and released as one unit
Each service repository SHALL carry one SemVer version for all of its components, recorded in Git tags `vX.Y.Z`. After every push to `main` that adds releasable commits, the repository SHALL maintain one open release pull request that proposes the next version and the `CHANGELOG.md` entries derived from the commits since the last release: a `fix` or `perf` raises the patch version, a `feat` the minor version, and a breaking change the major version. Merging the release pull request SHALL create the tag and a GitHub Release whose notes are the changelog entries. No release SHALL be created any other way.

#### Scenario: A fix is merged
- **WHEN** `fix: reject expired refresh tokens` is merged into authBuddy's `main` and the latest release is `v1.2.0`
- **THEN** the release pull request proposes `v1.2.1` and lists the fix in `CHANGELOG.md`

#### Scenario: A breaking change is merged
- **WHEN** `feat!: drop the legacy login endpoint` is merged and the latest release is `v1.2.1`
- **THEN** the release pull request proposes `v2.0.0`

#### Scenario: Only maintenance commits
- **WHEN** only `docs`, `test`, `ci`, or `chore` commits were merged since the last release
- **THEN** no release pull request proposes a new version

#### Scenario: The release pull request is merged
- **WHEN** a maintainer merges the release pull request for `v1.3.0`
- **THEN** the tag `v1.3.0` and a GitHub Release `v1.3.0` exist, and the release pull request is closed

### Requirement: A release publishes every deployable image
When a release is created, every deployable component of the repository SHALL be built from the tagged commit and pushed to `ghcr.io/rtcryo/<service>-<component>`, where `<service>` is the lowercase repository name, with the tags `X.Y.Z` and `X.Y`. Each image SHALL carry the OCI labels for version, source repository, and revision, and SHALL have a GitHub build provenance attestation. The packages SHALL be public and linked to their repository. The GitHub Release notes SHALL list every published image reference with its digest. An image tag `X.Y.Z` SHALL never be overwritten once pushed; re-running the publication for a version SHALL push only images whose `X.Y.Z` tag is missing. No image SHALL be tagged `latest`.

#### Scenario: calendarBuddy releases a version
- **WHEN** calendarBuddy releases `v1.4.0`
- **THEN** `ghcr.io/rtcryo/calendarbuddy-calendar-api:1.4.0` and `ghcr.io/rtcryo/calendarbuddy-ui:1.4.0` exist, `1.4` points to the same digests, and the GitHub Release lists both references with digests

#### Scenario: Publication fails halfway
- **WHEN** finanzBuddy's release `v2.1.0` pushed `finanzbuddy-api-gateway:2.1.0` but failed before pushing the other images, and a maintainer re-runs the publication
- **THEN** the missing images are pushed, `finanzbuddy-api-gateway:2.1.0` keeps its original digest, and the release notes list all three images

#### Scenario: Verify an image's origin
- **WHEN** an operator runs `gh attestation verify oci://ghcr.io/rtcryo/authbuddy-auth-service:1.0.0 --owner RtCryo`
- **THEN** the verification succeeds and names the authBuddy release workflow and the tagged commit

### Requirement: Production runs released images
The Compose file (`docker-compose.yml`) of every service repository SHALL reference each deployable component by its published image, pinned to the version variable `<SERVICE>_VERSION` (`AUTHBUDDY_VERSION`, `FINANZBUDDY_VERSION`, `CALENDARBUDDY_VERSION`) read from that repository's `.env`, and SHALL NOT build images. Starting the central stack without that variable SHALL fail with a message naming the variable. Building from the working trees SHALL happen only in the opt-in build mode of the central stack (`homebuddy up --build`), which tags the results `<service>-<component>:dev`; service repositories SHALL NOT have a `docker-compose.override.yml`. `.env.example` SHALL name the latest released version. Deploying and rolling back SHALL consist of setting the variable in the service's `.env` to a released version and running `homebuddy up`, which pulls the images and recreates the changed containers.

#### Scenario: Deploy a release
- **WHEN** an operator sets `CALENDARBUDDY_VERSION=1.4.0` in calendarBuddy's `.env` and runs `scripts/homebuddy.sh up`
- **THEN** the calendarBuddy containers run the `1.4.0` images without building and without a registry login, and the other containers are not recreated

#### Scenario: Version variable missing
- **WHEN** an operator starts the central stack while authBuddy's `.env` lacks `AUTHBUDDY_VERSION`
- **THEN** Compose fails with a message naming `AUTHBUDDY_VERSION`

#### Scenario: Local development
- **WHEN** a developer runs `scripts/homebuddy.sh up --build`
- **THEN** every component image of every service is built from the working tree and no image is pulled from GHCR for them

### Requirement: The root workspace has CI
The root repository SHALL run a CI workflow on every pull request to `main` and every push to `main` that validates the root OpenSpec with `--strict`; clones the service repositories from `repos.txt`, creates the `.env` files from their examples, and validates the root Compose configuration in the default and build modes; runs the container hardening check defined by `homebuddy-container-hardening` on those configurations; lints `scripts/repos.sh` and `scripts/homebuddy.sh` with ShellCheck and both PowerShell scripts with PSScriptAnalyzer; tests `scripts/repos.sh` under bash and `scripts/repos.ps1` under Windows PowerShell 5.1 and PowerShell 7 against the same fixture repositories; and runs `homebuddy init` through both bootstrap scripts on a Linux runner, comparing their output, exit codes, and created files. The tests SHALL fail when two equivalent scripts differ in output or exit code. The root repository SHALL NOT be released.

#### Scenario: The scripts drift apart
- **WHEN** a pull request changes the message `repos.sh` prints for a skipped repository without changing `repos.ps1`
- **THEN** the parity test fails and `ci` fails

#### Scenario: A clone fails
- **WHEN** the fixture manifest contains an unreachable repository
- **THEN** the test expects both scripts to report it, continue with the others, and exit non-zero

#### Scenario: A service change breaks the central stack
- **WHEN** the default branch of a service repository defines a Compose key that collides with another file
- **THEN** the next root CI run fails at the Compose validation step and names the conflicting key

#### Scenario: The bootstrap scripts drift apart
- **WHEN** a pull request changes the secrets `homebuddy.sh init` generates without changing `homebuddy.ps1`
- **THEN** the bootstrap parity test fails and `ci` fails

### Requirement: The Android app is built for one installation
androidBuddy SHALL be checked, versioned, and released as every service repository, except that its releases SHALL publish no container image and no installable file. Its CI SHALL build the app with a certificate authority made for that run. The installable app SHALL be built on the homeBuddy computer from a released version, with the CA certificate, the domain, and the address of that installation, and SHALL be installed over adb. The signing key SHALL be created on that computer, SHALL be kept outside version control, and SHALL stay the same, so that an update keeps the app's data. The app SHALL show its version in Android's app settings.

#### Scenario: Release
- **WHEN** the release pull request of androidBuddy is merged
- **THEN** a tag and a GitHub Release with its notes exist, and they contain neither an image nor an installable file

#### Scenario: Update the app
- **WHEN** a newer version is built and installed on the homeBuddy computer's tablet
- **THEN** the user is still signed in and the configured address is unchanged

#### Scenario: CA missing
- **WHEN** the app is built for installation before the bootstrap has created the CA
- **THEN** the build stops and says that `homebuddy init` has to run first

#### Scenario: Bootstrap with a repository without containers
- **WHEN** an operator runs `homebuddy up` with androidBuddy in the manifest
- **THEN** the repository is cloned, and no container, `.env` file, or network is created for it
