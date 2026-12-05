# Spec Delta

## MODIFIED Requirements

### Requirement: One central trace store serves every service
The root `docker-compose.yml` SHALL run the only trace store of a homeBuddy host, and its configuration SHALL be tracked in the root repository. The central telemetry collector defined by `homebuddy-logging` SHALL be the only receiver of traces from services and SHALL forward them to the trace store. A service repository SHALL NOT define its own trace store or trace collector. The trace stack SHALL run without a Compose profile, as part of the central stack defined by `homebuddy-stack`. The trace store SHALL keep traces in a named volume, so they survive recreating its container.

#### Scenario: Start tracing locally
- **WHEN** an operator runs `scripts/homebuddy.sh up` in the root workspace
- **THEN** the trace store starts together with the monitoring and log stack, and the collector accepts traces

#### Scenario: Recreate the trace store
- **WHEN** an operator recreates the trace store container
- **THEN** traces stored before remain searchable

### Requirement: Traces are read only through the Grafana portal
The `homeBuddy` Grafana folder SHALL contain a provisioned traces dashboard that shows request rate, error rate, and duration per component computed from traces and lets an operator search recent and failed traces by service and component, and the homeBuddy overview SHALL link to it. The trace store and the collector SHALL NOT be published as host ports, in any mode, or routed through Traefik, so that traces are reachable only through Grafana and its sign-in.

#### Scenario: Operator searches failed requests
- **WHEN** a signed-in operator opens the traces dashboard and selects finanzBuddy
- **THEN** recent traces with an error status of finanzBuddy's components are listed and open in the trace view

#### Scenario: Traces without a sign-in
- **WHEN** someone without a Grafana session tries to read traces through any homeBuddy host name or host port
- **THEN** no trace is returned
