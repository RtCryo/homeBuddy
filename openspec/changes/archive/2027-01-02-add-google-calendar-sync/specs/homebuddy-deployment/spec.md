# Spec Delta

## MODIFIED Requirements

### Requirement: Services connect over dedicated internal networks
No homeBuddy container SHALL join the implicit Compose `default` network or a network shared by all services. Containers SHALL be connected only through these networks, each internal unless stated otherwise:
- `homebuddy-ingress` (not internal): only Traefik, so that it can publish host ports.
- `homebuddy-edge`: Traefik, every product UI, authBuddy's UI, voiceBuddy, and the central Grafana. Over this network Traefik SHALL reach only those members. Its one other peer is the central Prometheus on the root network `homebuddy-traefik-metrics`, which the capability `homebuddy-edge` uses for scraping Traefik's metrics. Because a shared network is open in both directions, Traefik can also query Prometheus there; the central Prometheus SHALL therefore keep its administration and lifecycle APIs disabled.
- `<service>-identity` for each product (`finanzbuddy-identity`, `calendarbuddy-identity`): that product's API, that product's UI, and authBuddy, which SHALL be reachable on every identity network as `auth`, so the JWKS URI and the UI's `/api/auth/` upstream are the same for every product. voiceBuddy has `voicebuddy-identity` with the same rules. `authbuddy-identity` connects only authBuddy's UI and authBuddy, with the same alias.
- `<service>-metrics` for each service, as defined by `homebuddy-monitoring`.
- `<service>-backend` for each service: that service's components except its UI and calendarBuddy's egress relay, including its database and, for finanzBuddy, Kafka, the object storage, and the Kafka exporter. A UI SHALL NOT join any `<service>-backend` network. The one exception is voiceBuddy, whose application container serves both its UI and its API: it joins `voicebuddy-backend`, whose only other members are its egress relay and its speech service.
- `voicebuddy-embed`: voiceBuddy and the UI of every product that embeds voice control. A product UI SHALL reach voiceBuddy only over this network.
- `<service>-voice` for each product that voice control can operate (in this change `calendarbuddy-voice`): that product's API and voiceBuddy, which uses it only for the MCP endpoint defined by `homebuddy-voice`.
- `voicebuddy-egress` and `calendarbuddy-egress` (not internal): only the egress relay of that service, as defined by `homebuddy-container-hardening`.
- `calendarbuddy-google`: calendarBuddy's API and its egress relay. The relay SHALL NOT join `calendarbuddy-backend`.
- the root stack's own internal networks, which no service container joins.

A product API SHALL NOT be reachable from another product's containers, except from voiceBuddy over that product's `<service>-voice` network. The networks shared between Compose files (`homebuddy-edge`, every `<service>-identity`, every `<service>-metrics`, every `<service>-voice`, `voicebuddy-embed`) SHALL be declared external in the Compose files and SHALL be created as internal networks by the bootstrap defined by `homebuddy-stack`, which SHALL also re-create such a network when it exists without the internal flag and no container is attached. Every `<service>-identity` network SHALL have a fixed subnet inside `172.16.0.0/12`, set by the bootstrap, because authBuddy trusts forwarded client addresses only from that range; the bootstrap SHALL treat an identity network with another subnet like one without the internal flag. A new product service SHALL add its identity network, with such a subnet, and its backend network in its umbrella change.

#### Scenario: A UI reaches the identity service
- **WHEN** calendarBuddy's UI resolves `auth`
- **THEN** it reaches authBuddy over `calendarbuddy-identity`

#### Scenario: authBuddy's UI reaches only authBuddy
- **WHEN** a process in authBuddy's UI connects to `auth`, to authBuddy's PostgreSQL, and to a product API
- **THEN** only the connection to `auth` succeeds, over `authbuddy-identity`

#### Scenario: A product API fetches the signing keys
- **WHEN** a product API requests `http://auth:8080/.well-known/jwks.json`
- **THEN** the request reaches authBuddy over that API's identity network

#### Scenario: A UI cannot reach the database
- **WHEN** a process in finanzBuddy's UI connects to finanzBuddy's PostgreSQL, Kafka, or object storage by service name, container name, or alias
- **THEN** the name does not resolve and the connection fails

#### Scenario: Traefik cannot reach an API
- **WHEN** a process in Traefik connects to any product API, authBuddy's API, PostgreSQL, or Loki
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

#### Scenario: A product UI reaches voiceBuddy
- **WHEN** calendarBuddy's UI proxies a request under `/voice/`
- **THEN** it reaches voiceBuddy over `voicebuddy-embed`

#### Scenario: voiceBuddy reaches a registered product
- **WHEN** voiceBuddy connects to `calendarbuddy-calendar-api`
- **THEN** the connection succeeds over `calendarbuddy-voice`

#### Scenario: voiceBuddy cannot reach anything else
- **WHEN** a process in voiceBuddy connects to `finanzbuddy-api-gateway`, which has no voice control yet, or to any product database
- **THEN** the name does not resolve and the connection fails

#### Scenario: Only voiceBuddy reaches the speech service
- **WHEN** a process in Traefik, a product UI, or a product API connects to `voicebuddy-speech`
- **THEN** the name does not resolve and the connection fails

#### Scenario: calendarBuddy's relay cannot reach the database
- **WHEN** a process in calendarBuddy's egress relay connects to `postgres`
- **THEN** the name does not resolve and the connection fails
