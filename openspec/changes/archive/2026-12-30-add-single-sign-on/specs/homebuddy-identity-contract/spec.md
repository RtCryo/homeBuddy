# Spec Delta

## ADDED Requirements

### Requirement: User tokens are short-lived
authBuddy SHALL issue user tokens that expire at most 15 minutes after they were issued, and only as defined by `homebuddy-single-sign-on`. Consuming services SHALL NOT extend the validity of a token.

#### Scenario: Lifetime of a new token
- **WHEN** a product obtains or renews a token
- **THEN** its `exp` is at most 15 minutes after its `iat`

#### Scenario: Token used after signing out
- **WHEN** a token issued before the user signed out is presented 20 minutes after it was issued
- **THEN** every consuming service rejects it with 401
