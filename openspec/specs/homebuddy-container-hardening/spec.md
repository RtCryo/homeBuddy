# homebuddy-container-hardening Specification

## Purpose
Defines the security baseline every homeBuddy container meets, the narrow exceptions allowed and how they are recorded, how the Docker socket and secrets are handled, and the automated check that keeps the baseline from eroding.

## Requirements

### Requirement: Every container meets the hardening baseline
Every container of the `homebuddy` Compose project, including one-shot containers, SHALL:
- run with the security option `no-new-privileges`;
- drop all Linux capabilities and add back only capabilities listed as an exception for that container;
- run as a non-root user, unless it is listed as an exception;
- have a read-only root file system, with every writable path provided by a named volume or a `tmpfs` mount mounted `noexec` and `nosuid` where the component allows it;
- have a memory limit and a process (PID) limit;
- not be privileged, not use the host's network, PID, IPC, or user namespace, and not add devices;
- bind-mount host paths only read-only, and only configuration or secret files from the workspace (and, for the socket proxy alone, the Docker socket);
- use an image pinned to an explicit version tag, never `latest` or a tag without a version;
- rotate its Docker logs (`json-file`, `max-size: 10m`, `max-file: 3`);
- declare a healthcheck, unless the image contains no tool that can run one, which SHALL be listed as an exception;
- restart with `unless-stopped`, except one-shot containers.

Exceptions SHALL be listed per container, with the reason, in a single exceptions file in the root repository, and in `docs/ARCHITECTURE.md`.

#### Scenario: Inspect a running container
- **WHEN** an operator inspects any running homeBuddy container
- **THEN** it shows `no-new-privileges`, all capabilities dropped except its listed exceptions, a non-root user unless listed, a read-only root file system, and memory and PID limits

#### Scenario: Write outside the allowed paths
- **WHEN** a process in `calendarbuddy-calendar-api` tries to create a file in `/app` or `/usr`
- **THEN** the write fails with a read-only file system error, and the API keeps working

#### Scenario: Privilege escalation inside a container
- **WHEN** a process in a UI container runs a setuid binary
- **THEN** it does not gain additional privileges

### Requirement: The baseline is checked automatically
The root repository SHALL provide a check that reads the fully resolved Compose configuration of the default and build modes and fails, naming the container and the rule, when any container breaks a baseline rule that is not listed as its exception, or when an exception is listed for a container that no longer exists. Root CI SHALL run the check on every pull request and push to `main`.

#### Scenario: A change drops a hardening option
- **WHEN** a service change removes `read_only: true` from one of its containers
- **THEN** the hardening check fails in root CI and names the container and the rule

#### Scenario: A stale exception
- **WHEN** a container listed in the exceptions file is removed from every Compose file
- **THEN** the check fails and names the stale exception

### Requirement: Only the socket proxy touches the Docker socket
No homeBuddy container SHALL mount the Docker socket except a dedicated socket proxy, which SHALL mount it read-only, SHALL allow only the read-only Docker API requests that the central log collector needs (listing and inspecting containers, reading container logs, container events, listing networks, and the engine's version and ping), SHALL reject every other method and path, and SHALL be reachable only over an internal network whose only other member is the log collector. The proxy SHALL NOT publish a port.

#### Scenario: The collector reads logs
- **WHEN** a homeBuddy container writes a log line
- **THEN** the collector reads it through the socket proxy and it reaches the central log store

#### Scenario: Attempt to start a container through the proxy
- **WHEN** a client on the proxy's network sends a request to create, start, or exec into a container
- **THEN** the proxy rejects it and the Docker engine does not receive it

#### Scenario: Another container looks for the proxy
- **WHEN** Traefik, a UI, or a product API tries to resolve the socket proxy's name
- **THEN** the name does not resolve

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

### Requirement: Secrets stay out of images and version control
Passwords, keys, and tokens SHALL reach containers only through variables from Git-ignored `.env` files or through mounted secret files from Git-ignored directories. No image SHALL contain a secret, and no secret SHALL be committed to any repository. A private key SHALL be mounted only into the containers that use it. Example files SHALL contain only placeholders.

#### Scenario: Search the repositories for secrets
- **WHEN** an operator searches every repository's tracked files and every built image for the generated passwords and keys
- **THEN** none is found

#### Scenario: Signing key scope
- **WHEN** an operator lists the mounts of every container
- **THEN** the authBuddy signing key is mounted only in `authbuddy-auth-service`, and the TLS server key only in `homebuddy-traefik`
