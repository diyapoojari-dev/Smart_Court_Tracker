# Phase 6 – Security and backend reliability

## Completed

- Added a reusable isolated SQLite test fixture so API tests do not depend on the developer's local database.
- Added automated API tests for health, login and role mismatch, expired JWT rejection, lawyer/client case visibility, client restrictions on hearing edits, cross-lawyer hearing isolation, admin self-registration blocking, hearing creation, and notifications to both linked parties after hearing changes.
- Hearing notification event keys now include a random unique component so two rapid changes cannot collide on the database unique constraint.
- Hearing updates only create timeline/notification changes and trigger calendar sync when the request actually contains changes. Calendar sync failures remain non-blocking for hearing saves.
- Existing authorization remains enforced at the API layer: clients cannot edit hearings, lawyers cannot view or modify another lawyer's cases, and admin accounts cannot be self-registered.

## Verification

- `python -m pytest -q` – 9 tests passed.
- `python -m compileall -q app seed tests` – passed.
- Tests use an isolated in-memory SQLite database and mock the external Google Calendar sync call where needed.

## Still required before production

- Run Flutter `pub get`, formatter, analyzer, Android build and Windows build on a machine with the Flutter SDK. Those checks are not available in this environment.
- Configure and test real Google OAuth/Calendar and Firebase credentials on the target devices.
- Add reviewed Alembic migrations for existing deployments; do not rely on development `create_all` for production schema changes.
- Add rate limiting, refresh-token/session revocation, HTTPS deployment, secret rotation, backup/restore drills and operational monitoring before handling real client/court data.
- Use only authorised court data integrations. The included 100+ sample cases are synthetic demo records.
