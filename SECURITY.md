# Security Policy

## Supported versions
Only the latest release receives fixes while the project is pre-1.0.

## Reporting a vulnerability
Please **do not open a public issue**. Use GitHub's private reporting instead: **Security → Report a vulnerability** on this repository. You should get a response within 7 days.

## Scope notes
- The app stores data locally in an SQLite database inside the app's private storage.
- The app has no backend and no network communication. Any future optional sync feature will be documented here before release.
- Secrets (API keys, signing keys) must never be committed. Signing keys are kept out of the repo and supplied to CI via encrypted secrets.
