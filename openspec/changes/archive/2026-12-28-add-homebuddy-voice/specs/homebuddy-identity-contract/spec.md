# Spec Delta

## ADDED Requirements

### Requirement: Only voiceBuddy relays a user's token
voiceBuddy SHALL be the only service that forwards a user's token to another service. It SHALL forward the unmodified token that the user presented, only to the MCP endpoint of a product registered in its deployment configuration, and only while handling a request of that same user in a voice conversation. The receiving product SHALL validate the token as defined in "Services validate tokens the same way", including its own audience. voiceBuddy SHALL NOT store or log a token, SHALL NOT keep it beyond the request that carried it, and SHALL NOT use a credential of its own for tool calls.

#### Scenario: Delegated tool call
- **WHEN** voiceBuddy calls a calendarBuddy tool for a user's spoken command
- **THEN** it sends that user's token, and calendarBuddy validates it with the audience `calendarbuddy` and acts for that account

#### Scenario: Token expired before the confirmation
- **WHEN** the user presses Confirm after the token has expired
- **THEN** the actions do not run and the user is asked to sign in again

#### Scenario: Another service wants to forward a token
- **WHEN** a product API would need to call another product on a user's behalf
- **THEN** it does not forward the token, because that needs a new contract change
