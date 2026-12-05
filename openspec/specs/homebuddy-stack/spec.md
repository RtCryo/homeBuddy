# homebuddy-stack Specification

## Purpose
Defines the single homeBuddy Compose project and the bootstrap scripts that start it, so that one command brings up every homeBuddy service on any machine, whether or not homeBuddy ever ran there before.

## Requirements

### Requirement: One Compose project runs all of homeBuddy
The root `docker-compose.yml` SHALL define one Compose project named `homebuddy` that includes the `docker-compose.yml` of every service repository listed in `repos.txt` and defines the root services (edge, monitoring, logging, tracing). Starting, stopping, and updating homeBuddy SHALL NOT require running Compose in a service repository. Each included file SHALL be resolved with its own directory as the base for relative paths and its own `.env` file for variable interpolation, and the root services SHALL use the root `.env`. Every Compose service key SHALL equal its container name, so that the included files never define the same key. A service repository's `docker-compose.yml` SHALL NOT define Traefik, a Compose profile, a host port, or the implicit `default` network.

#### Scenario: Start everything with one command
- **WHEN** an operator runs `docker compose up -d` in the root workspace after the bootstrap has initialized the machine
- **THEN** the containers of the root stack, authBuddy, finanzBuddy, and calendarBuddy start in one project named `homebuddy`

#### Scenario: Included files do not collide
- **WHEN** `docker compose config` runs in the root workspace
- **THEN** it succeeds and lists every container exactly once, keyed by its container name

#### Scenario: A service repository is missing
- **WHEN** Compose runs in the root workspace while a service folder from `repos.txt` is absent
- **THEN** Compose fails with a message naming the missing compose file, and nothing is started

### Requirement: Bootstrap scripts start homeBuddy on any machine
The root workspace SHALL provide two equivalent scripts, `scripts/homebuddy.sh` (bash) and `scripts/homebuddy.ps1` (Windows PowerShell 5.1 and PowerShell 7), with the commands `init`, `up`, `down`, and `status` and identical output and exit codes. `init` SHALL prepare the machine without starting containers; `up` SHALL run `init` and then start the whole project and wait until every container with a healthcheck is healthy; `down` SHALL stop and remove the project's containers without removing volumes, networks shared with other runs, or secrets; `status` SHALL show each container's state and health and the URLs of the UIs. The scripts SHALL require only Git and a running Docker engine with Compose v2.20 or later on the host; every other tool they need (such as OpenSSL) SHALL run in a pinned helper container without network access. The scripts SHALL exit non-zero with a message naming the problem when Docker is not running, Compose is too old, or a step fails, and SHALL NOT start containers after a failed step.

#### Scenario: First start on a fresh machine
- **WHEN** an operator clones the root repository on a machine that never ran homeBuddy and runs `scripts/homebuddy.sh up`
- **THEN** the service repositories are cloned, every secret, `.env` file, certificate, and shared network is created, all containers become healthy, and the script prints the UI addresses and where to find the CA certificate

#### Scenario: Repeated start
- **WHEN** an operator runs `up` a second time without changes
- **THEN** no secret, `.env` value, certificate, or network is changed, and the stack is running as before

#### Scenario: Docker is not running
- **WHEN** an operator runs `up` while the Docker engine is stopped
- **THEN** the script exits non-zero with a message saying that Docker is not reachable, and changes no file

#### Scenario: Same result in both shells
- **WHEN** `init` runs once through `homebuddy.sh` and once through `homebuddy.ps1` on equivalent workspaces
- **THEN** both print the same messages and exit with the same code

### Requirement: Secrets are generated once and never rotated silently
`init` SHALL create each missing `.env` file (root and every service) from its `.env.example`, replacing every value marked as a secret in the example with a newly generated random value of at least 128 bits of entropy that contains only characters safe in `.env` files and JSON. For an existing `.env` file it SHALL add keys present in `.env.example` but missing from the file, generating secret values for them, and SHALL NOT change any existing value. It SHALL warn, without changing anything, when an existing secret still has a known placeholder or default value such as `change-me` or `minioadmin`. It SHALL generate the authBuddy signing key (RSA, at least 3072 bits, PKCS#8 PEM) when it is missing. Generated secret files and `.env` files SHALL be ignored by Git and SHALL be readable only by the host user where the host file system supports permissions, with one exception: on a Linux host, `init` SHALL let a dedicated group (GID 52000) read the key and certificate files that containers mount, and the Compose configuration SHALL give that group to exactly the containers that mount them. The CA key is mounted by no container and stays readable by the host user only. The scripts SHALL NOT print secret values.

#### Scenario: Fresh secrets
- **WHEN** `init` runs on a machine without any `.env` file
- **THEN** every database password, object storage key, internal API key, and the Grafana admin password are random and different from each other and from the example values, and `git status` in every repository shows none of these files

#### Scenario: Existing database password is kept
- **WHEN** finanzBuddy's `.env` already contains `DB_PASSWORD` and its database volume was initialized with it
- **THEN** `init` leaves the value unchanged and finanzBuddy's API still connects to its database after `up`

#### Scenario: New key in an example file
- **WHEN** a service release adds a secret key to its `.env.example` and the operator runs `up`
- **THEN** the key is appended to the existing `.env` with a generated value and all other lines are unchanged

#### Scenario: Non-root containers read their keys on Linux
- **WHEN** an unprivileged user runs `init` on a Linux host and Traefik and authBuddy start under their non-root users
- **THEN** Traefik reads its TLS files and authBuddy reads its signing key, while users outside GID 52000 other than the host user cannot read them

#### Scenario: Weak legacy value
- **WHEN** an existing `.env` contains `POSTGRES_PASSWORD=change-me`
- **THEN** `init` prints a warning naming the file and key, but not the value, and does not change it

### Requirement: Building from source is opt-in
The default start SHALL run the released images pinned in each service's `.env` and SHALL publish no host port other than those of the edge defined by `homebuddy-edge`. `up --build` SHALL additionally load the root `docker-compose.build.yml`, which builds every application component from the service working trees and tags it `<service>-<component>:dev`. The build mode SHALL publish no further host port. No Compose file that Docker Compose loads automatically SHALL publish a port or build an image.

#### Scenario: Default start publishes nothing else
- **WHEN** the stack runs after `up` without options
- **THEN** `docker ps` shows host ports only on the edge container

#### Scenario: Build from source
- **WHEN** a developer runs `up --build` after changing calendarBuddy's API
- **THEN** `calendarbuddy-calendar-api` runs the image `calendarbuddy-calendar-api:dev` built from the working tree
