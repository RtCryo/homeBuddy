# homebuddy-single-sign-on Specification

## Purpose
Defines how a user signs in once at authBuddy and then uses every homeBuddy product in that browser, how products obtain and renew user tokens, and how signing out ends all of it.

## Requirements

### Requirement: Users sign in only at authBuddy
authBuddy SHALL serve the only pages where a user enters a homeBuddy password or creates an account, at `auth.<HOMEBUDDY_DOMAIN>` and `auth.localhost`. A product SHALL NOT show such a form and SHALL NOT receive a password. No endpoint SHALL return a user token in exchange for a password. The pages SHALL name the product the user came from. Creating an account SHALL also sign the user in. Grafana is not part of single sign-on.

#### Scenario: Open a product without a sign-in
- **WHEN** a user who is not signed in opens `https://calendar.<HOMEBUDDY_DOMAIN>/settings`
- **THEN** authBuddy's sign-in page opens, and after signing in the user is on calendarBuddy's settings page

#### Scenario: Create an account
- **WHEN** a visitor who came from finanzBuddy creates an account at authBuddy
- **THEN** finanzBuddy opens for the new account without a second form

#### Scenario: Open the auth host directly
- **WHEN** a signed-in user opens `https://auth.<HOMEBUDDY_DOMAIN>/`
- **THEN** the page offers links to the products and a way to sign out, and no password form

### Requirement: One sign-in opens every product
While a browser is signed in at authBuddy, every product opened in it SHALL obtain its token without asking for credentials, including in new tabs and after a restart of the browser. The hosts under `HOMEBUDDY_DOMAIN` and the hosts under `localhost` SHALL each work this way; a sign-in for one group does not apply to the other.

#### Scenario: Second product
- **WHEN** a user signs in from finanzBuddy and then opens calendarBuddy and voiceBuddy in the same browser
- **THEN** both open for the same account without a form

#### Scenario: New tab
- **WHEN** a signed-in user opens calendarBuddy in another tab
- **THEN** it opens without a form

#### Scenario: On the host itself
- **WHEN** a user signs in through `https://finanz.localhost` and then opens `https://calendar.localhost`
- **THEN** calendarBuddy opens without a form

### Requirement: Products obtain tokens through an authorization code
A product SHALL obtain its first token by sending the browser to authBuddy and exchanging the authorization code it gets back, using PKCE with S256 and a `state` value that it checks. authBuddy SHALL return a code only to the exact registered callback address of a known product. A code SHALL be valid for one exchange, for at most 60 seconds, and only for the product, callback address, and PKCE challenge it was issued for. It SHALL be returned in a part of the address that browsers send to no server. A product SHALL return the user only to a page of its own. When the exchange fails, the product SHALL show an error with a way to try again and SHALL NOT start again by itself.

#### Scenario: Foreign callback address
- **WHEN** a link to authBuddy names a callback address that is not registered
- **THEN** authBuddy shows an error, issues no code, and does not redirect

#### Scenario: Code used twice
- **WHEN** a code is presented a second time
- **THEN** the exchange is refused, and the renewal credential issued for the first exchange no longer works

#### Scenario: Stolen code
- **WHEN** a code is presented without the matching PKCE verifier
- **THEN** no token is issued

#### Scenario: Response the product did not ask for
- **WHEN** a product's callback page is opened with a missing or wrong `state`
- **THEN** the product exchanges nothing and shows an error with a way to try again

#### Scenario: Return to another site
- **WHEN** a link asks the product to open `https://example.com` after signing in
- **THEN** the product opens its own start page

### Requirement: Products renew tokens without interrupting the user
A product SHALL renew its token through its own host before it expires, while the sign-in is active. The renewal credential SHALL be a cookie that scripts cannot read, that is sent only over HTTPS, only to the authentication path of that product's host, and only with requests from the same site. It SHALL work only for the product and the sign-in it was issued for. authBuddy SHALL refuse a renewal, exchange, or sign-out request whose `Origin` is not that product's. A product SHALL keep user tokens only in memory and SHALL remove tokens that earlier versions left in browser storage. Several tabs SHALL be able to renew at the same time. Only a refusal by authBuddy SHALL count as signed out; when authBuddy cannot be reached, the product SHALL keep the open page and try again.

#### Scenario: Long editing session
- **WHEN** a user edits an appointment for 40 minutes and saves it
- **THEN** it is saved without a sign-in page or a reload

#### Scenario: Several tabs
- **WHEN** ten tabs of one product renew their token at the same moment
- **THEN** every tab receives a token and stays signed in

#### Scenario: authBuddy restarts
- **WHEN** authBuddy is unavailable for a minute while a product page is open
- **THEN** the page and its input stay, and the product continues when authBuddy is back

#### Scenario: Credential of another product
- **WHEN** finanzBuddy's renewal credential is presented with calendarBuddy's origin
- **THEN** authBuddy refuses it

#### Scenario: Script reads browser storage
- **WHEN** a script on a product page reads cookies, `localStorage`, and `sessionStorage` of a signed-in user
- **THEN** it finds no user token and no renewal credential

### Requirement: A sign-in lasts 30 days without use and at most 90 days
A sign-in SHALL end when no product has obtained or renewed a token with it for 30 days, and at the latest 90 days after the password was entered. Until then it SHALL survive restarts of the browser and of authBuddy.

#### Scenario: Regular use
- **WHEN** a user signed in 60 days ago and opened a product at least once a week
- **THEN** products still open without a form

#### Scenario: Not used for a month
- **WHEN** no product was used in a browser for 31 days
- **THEN** the next visit asks for the password

#### Scenario: Maximum duration
- **WHEN** 90 days have passed since the password was entered
- **THEN** the next renewal is refused and the user signs in again

### Requirement: Signing out applies to every product in the browser
Signing out in any product or at authBuddy SHALL end the browser's sign-in with every renewal credential and unused code issued for it. The product where the user signs out SHALL immediately discard its token and the data it shows. Every other open product SHALL stop working for that sign-in when its token expires, at most 15 minutes later plus the clock skew that `homebuddy-identity-contract` allows, and then lead to the sign-in page. Sign-ins in other browsers and on other devices SHALL NOT be affected. When authBuddy cannot be reached, the product SHALL say that signing out did not succeed.

#### Scenario: Sign out in one product
- **WHEN** a user with finanzBuddy and calendarBuddy open signs out in finanzBuddy
- **THEN** finanzBuddy leads to the sign-in page at once, and calendarBuddy does so at most 16 minutes later

#### Scenario: Open a product after signing out
- **WHEN** a user signs out in finanzBuddy and then opens calendarBuddy in a new tab
- **THEN** the sign-in page opens

#### Scenario: Other device
- **WHEN** a user signs out on the computer while the phone is signed in to the same account
- **THEN** the phone stays signed in

#### Scenario: Other family account
- **WHEN** a user signs out and another account signs in while calendarBuddy is still open for the first account
- **THEN** that calendarBuddy page never shows data of one account with the token of the other

#### Scenario: Sign-out fails
- **WHEN** a user signs out while authBuddy is unavailable
- **THEN** the product says that the user is still signed in and offers to try again

### Requirement: Sign-in credentials are stored and logged safely
authBuddy SHALL store session identifiers, renewal credentials, and authorization codes only as hashes. No service SHALL write them, or a PKCE verifier, to a log, trace, or metric.

#### Scenario: Search after a sign-in
- **WHEN** an operator searches authBuddy's database, all logs, and all traces after a sign-in, renewal, and sign-out for the values the browser received
- **THEN** none of them is found
