# Spec Delta

## ADDED Requirements

### Requirement: Services connect over dedicated internal networks
No homeBuddy container SHALL join the implicit Compose `default` network or a network shared by all services. Containers SHALL be connected only through these networks, each internal unless stated otherwise:
- `homebuddy-ingress` (not internal): only Traefik, so that it can publish host ports.
- `homebuddy-edge`: Traefik, every product UI, and the central Grafana. Over this network Traefik SHALL reach only those members. Its one other peer is the central Prometheus on the root network `homebuddy-traefik-metrics`, which the capability `homebuddy-edge` uses for scraping Traefik's metrics. Because a shared network is open in both directions, Traefik can also query Prometheus there; the central Prometheus SHALL therefore keep its administration and lifecycle APIs disabled.
- `<service>-identity` for each product (`finanzbuddy-identity`, `calendarbuddy-identity`): that product's API, that product's UI, and authBuddy, which SHALL be reachable on every identity network as `auth`, so the JWKS URI and the UI's `/api/auth/` upstream are the same for every product.
- `<service>-metrics` for each service, as defined by `homebuddy-monitoring`.
- `<service>-backend` for each service: that service's components except its UI, including its database and, for finanzBuddy, Kafka, the object storage, and the Kafka exporter. A UI SHALL NOT join any `<service>-backend` network.
- the root stack's own internal networks, which no service container joins.

A product API SHALL NOT be reachable from another product's containers. The networks shared between Compose files (`homebuddy-edge`, every `<service>-identity`, every `<service>-metrics`) SHALL be declared external in the Compose files and SHALL be created as internal networks by the bootstrap defined by `homebuddy-stack`, which SHALL also re-create such a network when it exists without the internal flag and no container is attached. Every `<service>-identity` network SHALL have a fixed subnet inside `172.16.0.0/12`, set by the bootstrap, because authBuddy trusts forwarded client addresses only from that range; the bootstrap SHALL treat an identity network with another subnet like one without the internal flag. A new product service SHALL add its identity network, with such a subnet, and its backend network in its umbrella change.

#### Scenario: A UI reaches the identity service
- **WHEN** calendarBuddy's UI resolves `auth`
- **THEN** it reaches authBuddy over `calendarbuddy-identity`

#### Scenario: A product API fetches the signing keys
- **WHEN** a product API requests `http://auth:8080/.well-known/jwks.json`
- **THEN** the request reaches authBuddy over that API's identity network

#### Scenario: A UI cannot reach the database
- **WHEN** a process in finanzBuddy's UI connects to finanzBuddy's PostgreSQL, Kafka, or object storage by service name, container name, or alias
- **THEN** the name does not resolve and the connection fails

#### Scenario: Traefik cannot reach an API
- **WHEN** a process in Traefik connects to any product API, authBuddy, PostgreSQL, or Loki
- **THEN** the name does not resolve and the connection fails

#### Scenario: Another product cannot call an API
- **WHEN** a container of calendarBuddy connects to `finanzbuddy-api-gateway`
- **THEN** the name does not resolve, and the connection fails

#### Scenario: Missing shared network
- **WHEN** `docker compose up` runs without the bootstrap on a machine where `finanzbuddy-identity` does not exist
- **THEN** Compose fails with a message naming the missing network, and running the bootstrap creates it

#### Scenario: Legacy shared network without the internal flag
- **WHEN** the bootstrap finds `calendarbuddy-metrics` created earlier without `--internal` and no container attached to it
- **THEN** it re-creates the network as internal before starting the stack

#### Scenario: An identity network with another subnet
- **WHEN** the bootstrap finds `finanzbuddy-identity` with a subnet other than its fixed one and no container attached to it
- **THEN** it re-creates the network with the fixed subnet before starting the stack

## MODIFIED Requirements

### Requirement: Names and local ports do not collide
Container names SHALL use the `<service>-` prefix; containers of the root stack SHALL use the `homebuddy-` prefix. Every Compose service key SHALL equal its container name. No container except Traefik SHALL publish a host port, in any mode; Traefik's ports are defined by `homebuddy-edge`. Databases and the broker are reached with `docker exec`, not through a host port. A new service SHALL NOT publish a host port.

#### Scenario: Run all stacks locally
- **WHEN** a developer starts homeBuddy with `homebuddy up`
- **THEN** no container name or host port conflicts occur, and only Traefik publishes ports

## REMOVED Requirements

### Requirement: Services connect over the homebuddy network
**Reason**: The shared `homebuddy` network let Traefik, both UIs, authBuddy, and Grafana reach each other freely, and each service stack's Compose `default` network let a UI reach its database. Replaced by "Services connect over dedicated internal networks".
**Migration**: No script removes the old `homebuddy` network; it is unused after this change. UIs reach authBuddy as `auth` over their product's identity network; Traefik and Grafana use `homebuddy-edge`. Per-service changes `adopt-auth-central-stack`, `adopt-finanz-central-stack`, and `adopt-calendar-central-stack` move their containers to the new networks.

### Requirement: One shared Traefik serves all product domains
**Reason**: Traefik moves into the always-on central stack, configured from files instead of container labels, and serves the home network with a local CA instead of public domains with Let's Encrypt. Its behavior is now specified by the capability `homebuddy-edge`.
**Migration**: Remove the service-local Traefik services and Traefik labels; set `HOMEBUDDY_DOMAIN` (and optionally `HOMEBUDDY_BIND_ADDRESS`) in the root `.env` instead of `TRAEFIK_DOMAIN`, `CALENDAR_DOMAIN`, `MONITORING_DOMAIN`, and `TRAEFIK_ACME_EMAIL`; the `production` profile no longer exists.
