# Spec Delta

## MODIFIED Requirements

### Requirement: Prometheus reaches each service over its own metrics network
Each service SHALL have an internal Docker network named `<service>-metrics` (`authbuddy-metrics`, `finanzbuddy-metrics`, `calendarbuddy-metrics`, `voicebuddy-metrics`). Its members SHALL be only the central Prometheus, the central telemetry collector defined by `homebuddy-logging`, and that service's application components and scrape targets. The central Prometheus SHALL use it to scrape the service, and the service's components SHALL use it to send traces to the collector as defined by `homebuddy-tracing`. The central Prometheus and the collector SHALL join every metrics network and SHALL NOT join `homebuddy-edge` or any identity or backend network; Prometheus SHALL additionally join `homebuddy-traefik-metrics` as defined by `homebuddy-edge`. The metrics networks SHALL be declared external and created by the bootstrap defined by `homebuddy-stack`.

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

### Requirement: Scrape targets follow one naming convention
Every scrape job SHALL be named `<service>-<component>` (for example `finanzbuddy-api-gateway`, `authbuddy-auth-service`), SHALL address its target by container name, and SHALL attach a `service` label whose value is the lowercase service name (`authbuddy`, `finanzbuddy`, `calendarbuddy`, `voicebuddy`; `homebuddy` for the monitoring stack itself). Prometheus SHALL report each target that cannot be scraped as down.

#### Scenario: Query availability per service
- **WHEN** an operator queries `up` grouped by `service` and `job`
- **THEN** every scrape target of every service appears once, with its service and job

#### Scenario: A service is not running
- **WHEN** a service's stack is stopped or not deployed on the host
- **THEN** its targets are reported as down and the other services are unaffected
