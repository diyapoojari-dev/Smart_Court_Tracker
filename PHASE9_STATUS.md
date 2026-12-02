# Phase 9 — Calendar and Database Integration Readiness

## Implemented

- Google Calendar one-way synchronization for connected lawyer/client calendars. Scheduled hearings insert or update one-hour events. Cancelling, postponing, or completing a hearing removes its previously synced Google event. Restarting an old cancelled hearing creates a new Google event; already-deleted mappings are idempotent. Sync covers previously mapped events even when their hearing date is past.
- Existing `/api/v1/calendar/connect`, `/callback`, `/status`, `/sync`, `/disconnect` endpoints retained. Manual sync now reports `synced`, `removed`, and `failed` results; no authentication credentials are included in results. Google refresh tokens use Fernet encryption at rest.
- Admin-only `GET /api/v1/integrations/readiness` reports whether SQLite/MySQL is connected, whether Google Calendar has OAuth settings configured, and explicitly that **no official court database is connected**. This endpoint does not import, modify, or access any court system.
- MySQL 8.4 connection already supported by SQLAlchemy/PyMySQL and backend Docker Compose; instructions below include distinct database seeding. MySQL migration/replication from SQLite has NOT been performed.
- 16 backend tests pass, including 3 new integration tests for Google event insert/update/delete/resume and role enforcement. Python source compiles.

## Not implemented / needs credentials

- Google OAuth and live Google Calendar event operations were **not tested against Google** (credentials and Google test account not available). Configure an OAuth Web client with an exact registered callback, Calendar API enabled, and a Fernet key before testing.
- Production MySQL deployment and restore/recovery, Alembic migrations, automated external court import, two-way calendar sync, conflict resolution, remote Windows push, and signed app distribution remain incomplete.
- Direct official court database integration is intentionally disabled until authorized access, field mappings, provenance, legal review, security and permission scope are established.
- Flutter build and browser runtime not verified in this environment. The unresolved case-registration client search from Phase 7 remains open.

## SQLite local demo (recommended for first run)

From `backend`:

```powershell
py -3.13 -m venv .venv
.\.venv\Scripts\Activate.ps1
$env:DISABLE_SQLALCHEMY_CEXT = "1"
python -m pip install --no-cache-dir --no-binary=SQLAlchemy -r requirements.txt
Copy-Item .env.example .env
python -m seed.seed_demo
python -m uvicorn app.main:app --reload
```

Because Windows Application Control blocked a SQLAlchemy DLL on the user's system, an approved pure-Python installation was used. Never disable Windows security controls to run the demo.

## Optional MySQL setup — separate database, do not overwrite the demo

1. Install Docker Desktop, start its engine and run `docker compose up -d mysql` from `backend`.
2. Create `.env` from `.env.example`, and set `DATABASE_URL=mysql+pymysql://smartcourt_user:local_db_change_me@127.0.0.1:3306/smart_court_tracker?charset=utf8mb4` for **local demo only**. Change all compose example passwords before any deployment.
3. Run `python -m seed.seed_demo` to create the sample data in MySQL, then `python -m uvicorn app.main:app --reload`.
4. To confirm database selection, use `GET /api/v1/integrations/readiness` with an **admin** JWT; a lawyer/client JWT returns 403. Another option is `python -c "from app.database import engine; print(engine.dialect.name)"` from the backend directory, which prints `mysql` or `sqlite`. Do not print the connection URL (which contains credentials).
5. Important: changing `DATABASE_URL` switches to a different database. It **does not migrate old records**. The development app creates missing tables automatically; do not rely on that behavior for production schema changes. Backups and reviewed Alembic migrations are required before production.

## Google Calendar local OAuth

1. Enable Google Calendar API in Google Cloud, set up an OAuth consent screen and a Web application OAuth client, then add a callback URI, such as `http://localhost:8000/api/v1/calendar/callback` (the URI in `.env` must match exactly).
2. Configure `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, `GOOGLE_REDIRECT_URI`, and `FERNET_ENCRYPTION_KEY` in `backend/.env` (generate the key using `python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`). Do not commit keys to ZIPs or source control.
3. Start the API. As an authenticated user, use **Connect Google**, authorize event access in the browser, then return to the app and select **Sync hearings**. Each linked user must connect their own calendar.
4. After rescheduling, verify the calendar event is updated, and after cancellation/postponement verify the old event is removed. These live checks are required before claiming the integration is complete.

## Existing worker

`python -m app.notifications.run_due_once` checks due reminders once without Redis. For continuous background reminders, configure Redis and the Celery worker/beat. This needs an always-on deployment for reminders when the laptop is off.


## Synchronization reliability update

Phase 9+ adds an explicit `python -m app.integrations.reconcile` command for Google Calendar event reconciliation and schedules the same reconciliation every 15 minutes through Celery beat. The Flutter Alerts screen now displays synchronized, removed and failed counts. Detailed local credentials / MySQL setup is in `backend/INTEGRATION_SETUP.md`. These additions are tested offline; Google consent and live MySQL remain user-configured.
