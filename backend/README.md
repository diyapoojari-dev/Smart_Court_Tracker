# Smart Court Tracker — FastAPI backend foundation

Python FastAPI backend for the existing Flutter Android/Windows application.

## Implemented

- FastAPI app, health endpoint and versioned REST API.
- SQLAlchemy models for users, lawyer/client profiles, courts, cases, hearings, timelines, notifications, device tokens, calendar connections/events and audit logs.
- JWT authentication and Argon2 password hashing.
- Role-aware case visibility: lawyers see cases assigned to them; clients see only their own cases.
- Lawyer-only client directory, case creation, status updates and hearing scheduling/updates.
- Persistent notification inbox and device-token registration.
- Celery worker + Beat schedule that checks for hearings today/tomorrow and creates idempotent persistent reminders.
- Optional Firebase Cloud Messaging adapter for Android push.
- Demo seed: 4 lawyers, 12 clients, 5 courts, 100 synthetic cases and hearings.
- Docker Compose for local MySQL 8.4 and Redis 7.

## Quick local run (SQLite)

From this backend folder in PowerShell:

```powershell
py -m venv .venv
.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
Copy-Item .env.example .env
uvicorn app.main:app --reload
```

API docs: `http://127.0.0.1:8000/docs`
Health: `http://127.0.0.1:8000/health`

## MySQL + Redis

Start services:

```powershell
docker compose up -d mysql redis
```

Edit `.env`:

```env
DATABASE_URL=mysql+pymysql://smartcourt_user:local_db_change_me@127.0.0.1:3306/smart_court_tracker?charset=utf8mb4
REDIS_URL=redis://localhost:6379/0
```

Seed demo records:

```powershell
python -m seed.seed_demo
```

Demo accounts (synthetic; shared password for all): `DemoPass!2026`

- `lawyer1@smartcourt.demo`
- `lawyer2@smartcourt.demo`
- `client1@smartcourt.demo`
- `client2@smartcourt.demo`

## Run background reminder services

Start a Celery worker in one terminal:

```powershell
celery -A app.worker.celery_app worker --loglevel=INFO --pool=solo
```

Start Celery Beat in another:

```powershell
celery -A app.worker.celery_app beat --loglevel=INFO
```

The worker creates persistent reminders for scheduled hearings today and tomorrow. If Firebase credentials are configured, it attempts Android FCM delivery. Without credentials, records remain in the authenticated notification inbox.

## Endpoints

- `POST /api/v1/auth/register`
- `POST /api/v1/auth/login`
- `GET /api/v1/clients` (lawyer only; clients linked to that lawyer's cases)
- `GET /api/v1/cases`
- `POST /api/v1/cases` (lawyer only)
- `GET /api/v1/cases/{case_id}`
- `PATCH /api/v1/cases/{case_id}/status`
- `GET /api/v1/hearings`
- `POST /api/v1/hearings/case/{case_id}`
- `PATCH /api/v1/hearings/{hearing_id}`
- `GET /api/v1/notifications`
- `POST /api/v1/notifications/devices`
- `PATCH /api/v1/notifications/{notification_id}/read`
- `GET /health`

## Current limitations — do not treat these as completed

- Android push requires Firebase project setup, Android app configuration, permission prompts, FCM token registration, and an always-on deployed API/worker.
- Windows closed-app push delivery is not implemented yet. It needs a separate Windows-supported push delivery mechanism and device-side registration.
- A worker on a laptop cannot send scheduled reminders while that laptop is powered off. Production reminders require an always-on deployment.
- Google Calendar OAuth and event synchronisation are not implemented yet; only configuration and database model foundations exist.
- Official court data is not connected. Future integration must use a verified and authorised source.
- Alembic migration files and full automated API integration tests still need to be added before production deployment.

## Security before deployment

Set a cryptographically random `SECRET_KEY`, use HTTPS, restrict CORS, store secrets outside source control, use least-privilege database credentials, configure backups, add reviewed Alembic migrations, rate limits, audit events and data-retention controls. Do not use real client/case details in demonstration data.

## Google Calendar OAuth setup (Phase 5)

1. In Google Cloud Console, create/select a project and enable **Google Calendar API**.
2. Configure an OAuth consent screen. Add your test Google accounts while the app is in Testing.
3. Create an OAuth **Web application** client. Add the exact backend callback URI, for example `http://localhost:8000/api/v1/calendar/callback` (for a local demo only).
4. Copy `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, and `GOOGLE_REDIRECT_URI` into `.env`.
5. Generate a Fernet key with `python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"` and set `FERNET_ENCRYPTION_KEY`. Never commit `.env` or this key.
6. Restart the API. In the app, select **Connect Google**, approve Calendar event access, return to the app, then select **Sync hearings**.

The app creates/updates one-hour events on each connected user's primary calendar. Calendar failures do not prevent hearing records from being saved. Use HTTPS and a registered production callback before deployment; localhost OAuth is only for development.

## Firebase push setup (Phase 5)

1. Create a Firebase project and register the Android app using the Android application ID in `frontend/android/app/build.gradle.kts`.
2. Download `google-services.json` into `frontend/android/app/` and configure Firebase for the app. For iOS, add the matching `GoogleService-Info.plist` in Xcode.
3. Create a Firebase service account and set `FIREBASE_CREDENTIALS_PATH` to its JSON file on the backend host. Keep the service-account file out of source control.
4. Run `flutter pub get`, rebuild, sign in on an Android/iOS device, and check that its FCM token appears in the user's device tokens.
5. Run the Celery worker and beat process with Redis available. The backend worker sends stored notifications through FCM.

Android and iOS support remote FCM delivery after platform setup. Windows currently has local notification UI support only; remote Windows push requires a separate Windows notification provider and is not claimed as implemented.

## Phase 9 calendar and database updates

See [PHASE9_STATUS.md](../PHASE9_STATUS.md) for the current implementation, local MySQL setup, calendar event cancellation/rescheduling behavior, tests and known limitations. The Phase 9 integration readiness endpoint is administrator-only; it does **not** connect to any real court database.
