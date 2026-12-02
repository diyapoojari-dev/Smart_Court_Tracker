# Phase 5 – Calendar, device notifications and searchable case setup

## Implemented

- Lawyer case form loads court choices from `GET /courts` and uses a dropdown.
- Lawyer case form searches registered client accounts through `GET /clients/search?q=...` (minimum three characters; exact email supported) and lets the lawyer select a result. The endpoint is lawyer-only and does not return a complete client directory by default.
- Google Calendar OAuth start/callback/status/disconnect endpoints added.
- Google refresh tokens are encrypted at rest using a Fernet key from `FERNET_ENCRYPTION_KEY`.
- Hearing creation and changes attempt to create/update events in the connected lawyer's and client's primary Google calendars. Calendar errors do not block saving a hearing.
- Manual **Connect Google** and **Sync hearings** controls added to the Alerts screen.
- Firebase Core/Messaging and local-notification packages added. Android/iOS Firebase initialization, notification permission request, FCM token registration and foreground notification display are wired. The backend worker now attempts FCM delivery to Android and iOS tokens.
- Windows local notification display initialization is included. Remote Windows push is not implemented.
- Reminder toggle removed from the case form because reminders are controlled by the backend worker, not by that local switch.

## Backend verification

- `python -m compileall -q backend/app backend/seed` passed.
- FastAPI smoke tests passed using a temporary SQLite database: health, seeded lawyer login, court list (5 entries), client search, case creation, hearing creation/update, lawyer/client notification records, and client denial for lawyer-only client search.
- Google Calendar status endpoint returns disconnected when no connection exists. Connect endpoint correctly returns HTTP 503 until OAuth credentials and the encryption key are configured.
- Google OAuth browser consent and real event creation were not tested because this environment has no Google credentials and the Google client libraries could not be downloaded here.
- `pytest` found no automated tests in `backend/tests`; the folder currently contains only `__init__.py`.

## Required setup before real integrations work

### Google Calendar

Follow the full steps in `backend/README.md`: enable Calendar API, configure OAuth consent screen and web OAuth client, register `/api/v1/calendar/callback`, then set `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, `GOOGLE_REDIRECT_URI`, and a generated `FERNET_ENCRYPTION_KEY` in `.env`. Install backend dependencies from `requirements.txt` and restart the API. Sync is one-way from Smart Court Tracker to Google Calendar; it does not import changes made in Google Calendar back into the app.

### Firebase push

Add your own Firebase `google-services.json` to `frontend/android/app/` and configure iOS with its `GoogleService-Info.plist`. Configure `FIREBASE_CREDENTIALS_PATH` on the backend with a service-account JSON file. Do not commit secrets. Run Redis and both Celery worker/beat processes. Without these, push token registration/delivery is unavailable; the app still catches Firebase initialization errors and can continue to login.

### Flutter build

The Flutter SDK is not installed in this environment. Run `flutter pub get`, `dart format lib`, `flutter analyze`, then build/run Android and Windows locally. Firebase native configuration is required for FCM; local notification initialization is guarded so the app can start if platform setup is missing.

## Not implemented / limitations

- Google Calendar two-way sync, calendar event deletion reconciliation and invitation emails.
- Windows remote push service. Windows local notifications are not a substitute for server-initiated delivery while the app is closed.
- Official court-system data integration. All seed records remain synthetic demo data.
- Database migration for existing deployments to add or alter columns. Use the existing Alembic workflow before production rollout.
- Automated Flutter/widget/integration tests and full production deployment hardening.
