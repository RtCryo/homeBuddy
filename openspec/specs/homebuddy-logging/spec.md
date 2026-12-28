# homebuddy-logging Specification

## Purpose
Defines the single homeBuddy log stack: which container logs are collected centrally, how they are labeled and retained, how operators search them in the Grafana portal, and what every service may and may not write to its log.

## Requirements

### Requirement: One central log store serves every service
The root `docker-compose.yml` SHALL run the only log store and the only log collector of a homeBuddy host, and their configuration SHALL be tracked in the root repository. A service repository SHALL NOT define its own log store or log collector. The log stack SHALL run without a Compose profile, as part of the central stack defined by `homebuddy-stack`. The log store SHALL keep log entries in a named volume, so they survive recreating its container.

#### Scenario: Start logging locally
- **WHEN** an operator runs `scripts/homebuddy.sh up` in the root workspace
- **THEN** the central log store and log collector start together with the monitoring stack and every service

#### Scenario: Recreate the log store
- **WHEN** an operator recreates the log store container
- **THEN** log entries written before remain searchable

### Requirement: Logs of every homeBuddy container are collected
The collector SHALL collect the standard output and standard error of every running container whose name starts with `homebuddy-`, `authbuddy-`, `finanzbuddy-`, `calendarbuddy-`, or `voicebuddy-`, including containers started after the collector. It SHALL NOT collect logs of any other container on the host. Services SHALL write their logs to standard output or standard error; logs written only to files inside a container are not collected. Collecting logs SHALL NOT require a service container to join a network of the root stack. The collector SHALL read the Docker API only through the socket proxy defined by `homebuddy-container-hardening` and SHALL NOT mount the Docker socket.

#### Scenario: A service container writes a log line
- **WHEN** `calendarbuddy-calendar-api` writes a line to standard output
- **THEN** the line is searchable in the central log store within one minute

#### Scenario: A container starts later
- **WHEN** a service container is recreated or started after the collector
- **THEN** its logs are collected without restarting the collector

#### Scenario: A foreign container on the same host
- **WHEN** a container whose name has no homeBuddy service prefix writes to standard output
- **THEN** its log lines are not stored

#### Scenario: Socket proxy unavailable
- **WHEN** the socket proxy is stopped for a while and started again
- **THEN** the collector resumes collecting without a restart, and no other homeBuddy container is affected

### Requirement: Log entries follow one label convention
Every log entry SHALL carry the labels `service` (the lowercase service name, the same value as the `service` metric label: `authbuddy`, `finanzbuddy`, `calendarbuddy`, `voicebuddy`, or `homebuddy` for the root stack), `component` (the container name without its `<service>-` prefix, for example `calendar-api` or `postgres`), `container` (the container name), and `stream` (`stdout` or `stderr`). Labels SHALL NOT be derived from the content of a log line, so the number of label combinations does not grow with traffic, accounts, or records.

#### Scenario: Filter logs by service
- **WHEN** an operator queries logs with `{service="finanzbuddy"}`
- **THEN** the result contains the logs of every finanzBuddy container and of no other service

#### Scenario: Component label is independent of the Compose key
- **WHEN** an operator queries `{service="calendarbuddy", component="calendar-api"}`
- **THEN** the result contains the logs of `calendarbuddy-calendar-api`, although its Compose service key is the full container name

#### Scenario: Labels stay bounded
- **WHEN** many accounts sign in and many requests are logged
- **THEN** the set of label combinations stays limited to the running containers and their two streams

### Requirement: Logs are retained for 15 days
The log store SHALL delete log entries older than 15 days. Log entries SHALL NOT be copied to any other store.

#### Scenario: Old entries expire
- **WHEN** a log entry is older than 15 days
- **THEN** it is no longer returned by any query and its storage is reclaimed

### Requirement: Logs are read only through the Grafana portal
The central Grafana defined by `homebuddy-monitoring` SHALL have the log store provisioned as a datasource, without manual setup. The `homeBuddy` folder SHALL contain a provisioned logs dashboard showing the log volume per service, recent error output, and a log view filterable by service and component, and the homeBuddy overview SHALL link to it. The log store and the collector SHALL NOT be published as host ports, in any mode, or routed through Traefik, so that logs are reachable only through Grafana and its sign-in.

#### Scenario: Operator searches logs
- **WHEN** a signed-in operator opens the logs dashboard and selects calendarBuddy
- **THEN** recent log lines of every calendarBuddy container are shown, with the container and stream of each line

#### Scenario: Logs without a sign-in
- **WHEN** someone without a Grafana session tries to read logs through any homeBuddy host name or host port
- **THEN** no log entry is returned

### Requirement: Services do not log secrets
Every service SHALL NOT write passwords, password hashes, access tokens, refresh tokens, signing keys, session cookies, or full request or response bodies to its log. A service that finds such output in its log SHALL remove it in its own change.

#### Scenario: A user signs in
- **WHEN** a user signs in to authBuddy and then calls a product API with the issued token
- **THEN** no log entry of any service contains the password or the token
