# Spec Delta

## MODIFIED Requirements

### Requirement: Containers have no outbound internet access
Every homeBuddy network SHALL be internal, except the ingress network that only Traefik joins and `voicebuddy-egress`, which only voiceBuddy's egress relay joins. No container other than these two SHALL be able to open a connection to an address outside the host's Docker networks. The egress relay SHALL forward connections only to fixed destinations in its configuration, which are exactly the API hosts of the implemented AI providers (`api.openai.com` and `api.anthropic.com`, each on port 443), regardless of what a client requests. It SHALL pass TLS through without decrypting it, SHALL be reachable only by voiceBuddy, and SHALL hold no secret. A component that needs outbound access SHALL obtain it only through an explicit change of this capability.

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
