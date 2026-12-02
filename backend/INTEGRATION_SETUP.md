# Phase 9+ — Google Calendar, MySQL, and reminder synchronization

These instructions are for a **local development demonstration**. Court records in the seed are synthetic. The app is not linked to any official court database.

## A. Start with the existing SQLite demo (optional)

From `backend` in a Windows PowerShell terminal:

```powershell
py -3.13 -m venv .venv
.\.venv\Scripts\Activate.ps1
$env:DISABLE_SQLALCHEMY_CEXT = "1"
python -m pip install --no-cache-dir --no-binary=SQLAlchemy -r requirements.txt
Copy-Item .env.example .env
python -m seed.seed_demo
python -m uvicorn app.main:app --reload
```

> If you already have a `.venv` and `.env`, do not overwrite them or reseed an active database. Previous Windows Application Control restrictions may require an administrator-approved Python environment. Do not disable Windows protections.

## B. Google Calendar OAuth (real accounts)

1. In [Google Cloud Console](https://console.cloud.google.com/), create/select a project.
2. Enable the **Google Calendar API** for that project.
3. Configure the OAuth consent/branding and audience settings for your test users. Add the Google accounts that will test your app if the OAuth app is in test mode. No production verification is implied.
4. Create OAuth client credentials, application type **Web application** (the OAuth callback runs on FastAPI, even though the frontend uses Flutter).
5. Under **Authorized redirect URIs**, register **exactly**:
   `http://localhost:8000/api/v1/calendar/callback`
6. In `backend/.env`, set:

```dotenv
GOOGLE_CLIENT_ID=YOUR_GOOGLE_WEB_CLIENT_ID
GOOGLE_CLIENT_SECRET=YOUR_GOOGLE_WEB_CLIENT_SECRET
GOOGLE_REDIRECT_URI=http://localhost:8000/api/v1/calendar/callback
FERNET_ENCRYPTION_KEY=GENERATE_IN_NEXT_COMMAND
```

Generate the encryption key **locally**, and paste its output into `.env`:

```powershell
python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
```

Use a different, randomly generated `SECRET_KEY` in the local `.env` if it still contains a sample value. Keep these secrets **out of the repository, messages, screenshots and ZIPs**. Changing Fernet keys later without a migration makes previously stored Google refresh tokens unreadable.

7. Restart FastAPI. Log in to Smart Court Tracker as the lawyer. Open **Alerts → Connect Google**. Give Google the requested calendar-event permission. After the FastAPI callback confirms success, return to the app and choose **Refresh status → Sync hearings**.
8. Repeat the connection with the client account if you want that client to receive events in *their own* Google Calendar. It is not automatic when only the lawyer connects.
9. Test with fictional cases: schedule a hearing, check Google Calendar, reschedule it, check the new date, then cancel it and verify the event is removed. If an API request fails, reconnect or use **Sync hearings** after fixing the issue.

The integration is **one-way (Smart Court Tracker → Google Calendar)**. Edits made directly in Google Calendar do not update court hearings. Google Calendar is a convenience reminder, not an authoritative case status source.

## C. Run automatic calendar reconciliation

Run once, from backend (`.venv` active):

```powershell
python -m app.integrations.reconcile
```

The output reports numbers of connections, synced events, removals and failures **without printing private token values**. If a connection is unconfigured or disconnected, it will not create events.

For regular synchronization, start Redis and the worker/scheduler (requires Docker Desktop):

```powershell
docker compose up -d redis
```

Open two **separate** backend terminals (activate `.venv` in each):

```powershell
celery -A app.worker.celery_app worker --loglevel=INFO --pool=solo
```

```powershell
celery -A app.worker.celery_app beat --loglevel=INFO
```

Celery beat checks reminders every minute and calendar reconciliation every 15 minutes. Keep worker and beat running to process those jobs. For a local demo without Redis, you can run `python -m app.notifications.run_due_once` and `python -m app.integrations.reconcile` manually. Firebase push still needs its own service configuration and devices; Chrome in-app alerts do not prove background push.

## D. MySQL (separate from Google Calendar)

If Docker Desktop is installed, run this from backend:

```powershell
docker compose up -d mysql
```

Change `DATABASE_URL` in `backend/.env` to:

```dotenv
DATABASE_URL=mysql+pymysql://smartcourt_user:local_db_change_me@127.0.0.1:3306/smart_court_tracker?charset=utf8mb4
```

The values above correspond to the **development-only** credentials in `docker-compose.yml`. Change them before any shared deployment. Restart FastAPI and seed this **new** MySQL database:

```powershell
python -m seed.seed_demo
python -m uvicorn app.main:app --reload
```

Changing `DATABASE_URL` switches databases; it **does not migrate SQLite data**. `Base.metadata.create_all()` is for development only. Production needs reviewed Alembic migrations, access controls, backups, and secret management.

## E. What is and isn't verified

- Automated **offline** tests cover insert/update/delete calendar event operations and periodic reconciliation.
- Real Google OAuth and event creation cannot be verified without the user's own Google Cloud app and consent.
- Live MySQL connectivity cannot be verified without a MySQL service running locally.
- The `integrations/readiness` endpoint is **admin-only** and does not connect to real courts.
- Official court record integration remains future work requiring authorized data access.
