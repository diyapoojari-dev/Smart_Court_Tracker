# Phase 2 — FastAPI backend foundation status

## Completed in source

- FastAPI app and versioned REST routes.
- SQLAlchemy entities for users, profiles, courts, cases, hearings, timelines, notifications, device tokens, calendar connection/event foundations and audit logs.
- JWT authentication and Argon2 password hashing.
- Role-aware case list/detail access and lawyer-only case creation/status updates.
- Lawyer-only client directory limited to clients linked through that lawyer's cases.
- Hearing create/update routes with persistent notification records for the assigned lawyer and linked client.
- Persistent notification inbox, device token registration and mark-as-read endpoint.
- Celery worker/Beat reminder task for hearings today/tomorrow.
- Optional Android FCM delivery adapter.
- Demo seed for 4 lawyers, 12 clients, 5 courts and 100 synthetic cases with hearings.
- Local MySQL 8.4 + Redis Docker Compose configuration.

## Checks run

- Python source compilation: passed.
- FastAPI app import and route registration: passed.
- API smoke test using SQLite: passed for health, registration, login tokens, lawyer case creation, client visibility, hearing creation and linked notifications.
- Demo seed verification using SQLite: passed; 16 users, 100 cases and 100 hearings created.

## Not yet implemented

- Flutter-to-FastAPI integration.
- Firebase Android project configuration and real-device push test.
- Windows push delivery while the desktop app is closed.
- Google Calendar OAuth and event sync.
- Alembic migration scripts and full automated regression suite.
- Production hosting/deployment and HTTPS.
- Official court data connector (requires authorised source/API).
