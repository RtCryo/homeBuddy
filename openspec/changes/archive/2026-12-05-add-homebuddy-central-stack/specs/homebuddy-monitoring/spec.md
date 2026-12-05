# Spec Delta

## MODIFIED Requirements

### Requirement: One central monitoring stack serves every service
The root `docker-compose.yml` SHALL run the only Prometheus and the only Grafana of a homeBuddy host, and their configuration and provisioned dashboards SHALL be tracked in the root repository. A service repository SHALL NOT define its own Prometheus or Grafana. The central monitoring services SHALL run without a Compose profile, as part of the central stack defined by `homebuddy-stack`. Prometheus SHALL retain samples for 15 days in a named volume.

#### Scenario: Start monitoring locally
- **WHEN** an operator runs `scripts/homebuddy.sh up` in the root workspace
- **THEN** the central Prometheus and Grafana start together with every service, and no other Prometheus or Grafana runs

#### Scenario: Start the production stack
- **WHEN** an operator runs the former production command `docker compose -f docker-compose.yml --profile production up -d` on an initialized machine
- **THEN** the same central stack starts, including Traefik, Prometheus, and Grafana, because no service depends on a profile

### Requirement: Prometheus reaches each service over its own metrics network
Each service SHALL have an internal Docker network named `<service>-metrics` (`authbuddy-metrics`, `finanzbuddy-metrics`, `calendarbuddy-metrics`). Its members SHALL be only the central Prometheus, the central telemetry collector defined by `homebuddy-logging`, and that service's application components and scrape targets. The central Prometheus SHALL use it to scrape the service, and the service's components SHALL use it to send traces to the collector as defined by `homebuddy-tracing`. The central Prometheus and the collector SHALL join every metrics network and SHALL NOT join `homebuddy-edge` or any identity or backend network; Prometheus SHALL additionally join `homebuddy-traefik-metrics` as defined by `homebuddy-edge`. The metrics networks SHALL be declared external and created by the bootstrap defined by `homebuddy-stack`.

#### Scenario: Prometheus scrapes a product API
- **WHEN** the central Prometheus scrapes `calendarbuddy-calendar-api:8080`
- **THEN** the request reaches calendarBuddy's API over `calendarbuddy-metrics`

#### Scenario: A product API sends traces
- **WHEN** `calendarbuddy-calendar-api` sends spans to `homebuddy-alloy`
- **THEN** they reach the collector over `calendarbuddy-metrics`

#### Scenario: Another stack tries to use a metrics network
- **WHEN** a container of finanzBuddy tries to resolve `calendarbuddy-calendar-api`
- **THEN** the name does not resolve, because finanzBuddy's containers are not members of `calendarbuddy-metrics`

#### Scenario: Missing metrics network
- **WHEN** Compose starts the stack without the bootstrap on a host where a metrics network does not exist
- **THEN** startup fails with a message naming the missing network

### Requirement: Grafana and Prometheus access is restricted
Grafana SHALL be reachable only through the central Traefik over HTTPS at `monitoring.<HOMEBUDDY_DOMAIN>` and `monitoring.localhost`, as defined by `homebuddy-edge`, and SHALL use HTTPS-only session cookies. Prometheus SHALL NOT be routed through Traefik. Neither Prometheus nor Grafana SHALL be published as a host port. Grafana SHALL require a sign-in, SHALL NOT allow anonymous access or self sign-up, and SHALL take its admin password from `GRAFANA_ADMIN_PASSWORD`; the stack SHALL NOT start without it.

#### Scenario: Open the portal in production
- **WHEN** an operator opens `https://monitoring.<HOMEBUDDY_DOMAIN>` without a session
- **THEN** Grafana shows its sign-in page over a certificate from the homeBuddy CA, and no dashboard is visible before sign-in

#### Scenario: Prometheus in production
- **WHEN** the central stack runs
- **THEN** Prometheus is reachable only from inside the root stack, not from the host network or any homeBuddy host name

#### Scenario: Missing admin password
- **WHEN** the root stack starts without `GRAFANA_ADMIN_PASSWORD`
- **THEN** Compose refuses to start and names the missing variable

### Requirement: New services join monitoring in their umbrella change
A new service's umbrella change SHALL add its metrics network to the bootstrap and the architecture documentation, its scrape jobs and dashboards folder to the root monitoring configuration, and a per-service change that exposes its metrics and joins its metrics network.

#### Scenario: Add a fourth service
- **WHEN** a new service is added to the workspace
- **THEN** after its umbrella change it appears on the homeBuddy overview with its own folder and metrics network
