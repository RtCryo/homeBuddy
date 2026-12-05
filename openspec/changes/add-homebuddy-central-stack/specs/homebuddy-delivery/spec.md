# Spec Delta

## MODIFIED Requirements

### Requirement: Every service repository runs the CI baseline
Each service repository SHALL run one CI workflow on every pull request to `main` and every push to `main`, and on no other branch trigger. For every component it SHALL check formatting or lint, compile, and run the component's tests. It SHALL build every deployable Docker image of the repository without pushing it, validate its Compose file (`docker compose -f docker-compose.yml config`), and run `openspec validate --all --strict` with a pinned OpenSpec version. Repository-specific checks MAY be added as further jobs of the same workflow. A new service repository SHALL adopt the baseline in its umbrella change.

#### Scenario: A pull request breaks formatting
- **WHEN** a pull request to `main` contains a Java file that violates the repository's formatter rules
- **THEN** the CI workflow fails

#### Scenario: A pull request breaks a Dockerfile
- **WHEN** a pull request changes a component so that its Docker image no longer builds
- **THEN** the CI workflow fails, although every test passes

#### Scenario: A push to a feature branch
- **WHEN** a contributor pushes to a branch other than `main` without opening a pull request
- **THEN** the CI workflow does not run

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
