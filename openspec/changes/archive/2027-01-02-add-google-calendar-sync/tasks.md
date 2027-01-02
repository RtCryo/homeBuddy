# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service changes.

## 1. Trial with assistants

- [x] 1.1 Try Google Assistant on the tablet as a way to add appointments, and let the owner decide.
  - Decided on 2027-01-02: no assistant outside homeBuddy; only the synchronization stays. Alexa was dropped before. Results in design.md.

## 2. Root workspace: contract for the relay

- [x] 2.1 Allow `calendarbuddy-egress` as a network that is not internal and has the relay as its only member in `scripts/ci/check-hardening.sh`. Verify that the check passes with calendarBuddy's Compose file and fails when calendar-api joins that network.

## 3. calendarBuddy: `add-google-calendar-sync`

- [ ] 3.1 Verify that [`add-google-calendar-sync`](../../../../calendarBuddy/openspec/changes/archive/2027-01-02-add-google-calendar-sync/tasks.md) is implemented, that its `ci` check passes, and that it is released.

## 4. Root workspace: documentation

- [x] 4.1 Describe the relay, its networks, and the synchronization in `docs/ARCHITECTURE.md`. Verify the network table against `docker network inspect` of the running stack.
- [x] 4.2 Explain in `README.md` how to create the Google Cloud project, where its id and secret go, how to connect, and how to reach the calendar from a phone. Verify that the owner can follow it without help.
  - Written. The owner decided on 2027-01-02 that they do not have to follow it as a check.

## 5. Verification of the whole system

- [x] 5.1 With the owner's consent, on the local stack: create, change, and delete an appointment on a phone and verify that the tablet shows it, and that an appointment entered on the tablet appears on the phone.
  - Done on 2027-01-02 with the tablet and the Google web page; the owner dropped the phone.
- [x] 5.2 Verify from inside `calendarbuddy-calendar-api` that `example.com`, `accounts.google.com`, and a public IP address cannot be reached, and from inside the relay that `postgres` does not resolve.
- [x] 5.3 Verify that no token, client secret, title, or calendar name is found in the logs, Loki, Tempo, or Prometheus.

## 6. Completion

- [ ] 6.1 Archive calendarBuddy's change, then this one, and open the pull requests afterwards. Verify that `openspec validate --all --strict` passes in both repositories.
