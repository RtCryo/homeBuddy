# Spec Delta

## MODIFIED Requirements

### Requirement: Containers have no outbound internet access
Every homeBuddy network SHALL be internal, except the ingress network that only Traefik joins, `voicebuddy-egress`, which only voiceBuddy's egress relay joins, and `calendarbuddy-egress`, which only calendarBuddy's egress relay joins. No container other than these three SHALL be able to open a connection to an address outside the host's Docker networks. An egress relay SHALL forward connections only to fixed destinations in its configuration, each on port 443, regardless of what a client requests: voiceBuddy's relay exactly to the API hosts of the implemented AI providers (`api.openai.com` and `api.anthropic.com`), and calendarBuddy's relay exactly to `oauth2.googleapis.com` and `www.googleapis.com`. A relay SHALL pass TLS through without decrypting it, SHALL be reachable only by the service it belongs to, and SHALL hold no secret. A component that needs outbound access SHALL obtain it only through an explicit change of this capability.

#### Scenario: A compromised API tries to exfiltrate data
- **WHEN** a process in `finanzbuddy-api-gateway` connects to a public IP address
- **THEN** the connection fails

#### Scenario: Name resolution stays internal
- **WHEN** a product UI resolves `auth`
- **THEN** it resolves to authBuddy over its identity network

#### Scenario: voiceBuddy opens a provider session
- **WHEN** voiceBuddy sends a request to the selected provider's API
- **THEN** it reaches that provider's API host on port 443 through the egress relay, with the provider's certificate verified by voiceBuddy

#### Scenario: voiceBuddy tries another destination
- **WHEN** a process in voiceBuddy connects to a public address directly, or asks the egress relay for `example.com`
- **THEN** no connection to that destination is made

#### Scenario: calendarBuddy synchronizes with Google
- **WHEN** calendar-api sends a request to the Google Calendar API
- **THEN** it reaches `www.googleapis.com` on port 443 through calendarBuddy's relay, with Google's certificate verified by calendar-api

#### Scenario: calendarBuddy tries another destination
- **WHEN** a process in calendar-api connects to a public address directly, or asks its relay for `example.com` or `api.openai.com`
- **THEN** no connection to that destination is made
