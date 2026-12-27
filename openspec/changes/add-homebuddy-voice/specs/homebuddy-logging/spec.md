# Spec Delta

## MODIFIED Requirements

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
