# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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
