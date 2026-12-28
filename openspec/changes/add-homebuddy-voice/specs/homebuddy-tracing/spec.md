# Spec Delta

## MODIFIED Requirements

### Requirement: Traces follow one naming and propagation convention
Every span SHALL carry the resource attributes `service.name`, set to `<service>-<component>` (the same value as the component's scrape job, for example `finanzbuddy-api-gateway`), and `service.namespace`, set to the lowercase service name (`authbuddy`, `finanzbuddy`, `calendarbuddy`, `voicebuddy`). Components SHALL propagate trace context with the W3C Trace Context headers on every HTTP call and in the headers of every Kafka message between homeBuddy components, so that one request forms one trace across components and services. A message published asynchronously on behalf of a request, such as through an outbox, SHALL continue the trace of that request.

#### Scenario: Request across two services
- **WHEN** a product API validates a token and fetches authBuddy's signing keys during a request
- **THEN** the product API's request span and its outgoing call to authBuddy belong to the same trace

#### Scenario: Document upload through Kafka
- **WHEN** a user uploads a statement to finanzBuddy and the parser processes it
- **THEN** the upload request, the Kafka publish, the parser's processing, and its status callback appear in one trace with `finanzbuddy-api-gateway` and `finanzbuddy-parser-service` spans

#### Scenario: Search by service
- **WHEN** an operator searches traces with `resource.service.namespace = "calendarbuddy"`
- **THEN** the result contains traces of calendarBuddy's components and of no other service unless they took part in the same trace
