# Smart Court Tracker

Smart Court Tracker is a Flutter application for Android and Windows with a Python FastAPI backend.

## Project layout

- `frontend/` — existing Flutter application (Android and Windows platform folders retained).
- `backend/` — FastAPI REST API, SQLAlchemy models, authentication, case/hearing routes, notification records, Celery reminder worker and demo-data seeder.

## Phase 2 backend foundation

The FastAPI backend foundation is implemented. See [`backend/README.md`](backend/README.md) for setup, environment configuration, API routes, demo credentials and current limitations.

### Backend capabilities implemented

- JWT login/registration with Argon2 password hashing.
- Lawyer/client roles and server-side case access restrictions.
- Lawyer's linked-client directory.
- Persistent cases, hearings, timeline entries and notification inbox.
- Hearing creation and updates notify both assigned lawyer and linked client in the database.
- Celery/Redis reminder processing for hearings today and tomorrow.
- Firebase Cloud Messaging adapter for Android/iOS push delivery after project credentials are configured.
- Demo seed script creates 100 synthetic cases linked to 4 lawyers, 12 clients and 5 courts.

## Current integration status (Phase 5)

The Flutter login, case list, hearing list, case creation, timeline and notification inbox use the FastAPI backend. Lawyers can search clients by name/email and select courts from backend-provided lists rather than typing database IDs.

Google Calendar integration now has an OAuth connection flow, encrypted refresh-token storage, event creation/update for each connected party, and a manual sync control. It is one-way from Smart Court Tracker to Google Calendar; edits made directly in Google Calendar are not imported back. It requires the user's own Google Cloud OAuth credentials and encryption key in the backend `.env`.

Android/iOS Firebase Messaging token registration and foreground notification display are wired into the app. Actual remote delivery still requires Firebase native app configuration, a backend service-account file, and the always-running API/Celery/Redis services. Windows local notification display is included, but remote Windows push is not implemented.

Flutter SDK was unavailable in the build environment, so Flutter dependency resolution, Dart analysis and Android/Windows builds remain unverified. See `PHASE5_STATUS.md` for test results and setup steps.

## Demo-data warning

All generated names, courts, cases and hearing details are synthetic demonstration records. They are not official court records and must not be used to make legal decisions.

## Phase 4 workflows
Lawyers can now create cases through the API, optionally schedule the first hearing, reschedule a hearing, and mark a case disposed. Case details load the backend timeline. The alerts screen loads server notifications and supports marking them as read. Case creation uses searchable client results and a court dropdown; see `PHASE5_STATUS.md` for current setup and remaining work.

## Phase 6 reliability checks

The backend now includes automated API/security tests. From the `backend` folder, run:

```bash
python -m pip install -r requirements.txt
python -m pytest -q
python -m compileall -q app seed tests
```

The tests use an isolated in-memory SQLite database and do not require Google or Firebase credentials. External calendar/push delivery and Flutter builds still require their own credentials and a local Flutter SDK; see `PHASE6_STATUS.md`.
