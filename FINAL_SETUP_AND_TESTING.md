# Smart Court Tracker — integrated final review package

This is the latest uploaded project with integrated fixes and an invitation/lawyer directory enhancement. It **does not include your existing database or `.env`**. It is a development/demo release, not certified for real court data.

## Changes in this integrated build

- Lawyer creates a one-time, 7-day, email-bound client invitation code under **Home → Invite new client**, or in **Register a case** if no client matches. The lawyer must share the code privately (automatic email delivery is **not configured**). The invited person selects Client → Create account, uses the exact invited email, and enters the code. The new client can then be selected during case registration.
- Clients can open **Home → Discover lawyers** and filter lawyers by case category. The UI shows actual tracked-case counts from the local database, not fabricated win rates. Demo accounts are identified.
- Case disposal/closure cancels remaining scheduled hearings, invalidates pending reminders, updates case timeline, and requests removal of linked calendar events. Unreachable Google Calendar connections are reconciled in a later cycle.
- Due-hearing reminder generation excludes closed/disposed cases. Previously stored notifications can be delivered if users register FCM later.
- Firebase web messaging service worker uses the PUBLIC configuration from your own `firebase_options.dart` (no private key).
- Logout attempts to deactivate the account's current FCM device token.
- Google Calendar network operations have a 30-second HTTP timeout.

## Preserve your existing working data/credentials

1. **Back up your working project folder before replacing files**.
2. Extract this ZIP to a DIFFERENT folder. Copy your old `backend/.env` into the new `backend` directory (on YOUR laptop; never upload it here). Ensure the original Fernet key remains exactly the same so existing encrypted Google Calendar tokens work.
3. Your SQLite database was excluded. Identify your current SQLite database location from `DATABASE_URL` in `backend/.env`, stop running backend, reminder and calendar processes, then copy the original DB into the equivalent new location. With default URL `sqlite:///./smart_court_tracker.db`, the DB is `backend/smart_court_tracker.db` when launched from `backend`.
4. Do not regenerate a Firebase service-account private key or Google OAuth client unless needed. Keep the Firebase service-account JSON OUTSIDE the ZIP/repo and retain your existing `FIREBASE_CREDENTIALS_PATH`.
5. Flutter PUBLIC config in `lib/firebase_options.dart` and `web/firebase-messaging-sw.js` is already present. Ensure your runtime VAPID public key matches the Firebase project.

## Run on Windows, four terminals

Backend (terminal 1):
```powershell
cd "<EXTRACTED_PROJECT>\backend"
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
python -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

If backend `.venv` doesn't exist in the extracted copy, create it with `py -3.13 -m venv .venv` and install dependencies. On restricted Windows machines use your already-working backend virtual environment rather than bypassing Windows security.

Reminder scheduler (terminal 2, from backend folder, virtual env active):
```powershell
while ($true) {
  python -m app.notifications.run_due_once
  Start-Sleep -Seconds 60
}
```

Calendar reconciliation (terminal 3, from backend folder, virtual env active):
```powershell
while ($true) {
  python -m app.integrations.reconcile
  Start-Sleep -Seconds 900
}
```

Flutter (terminal 4):
```powershell
cd "<EXTRACTED_PROJECT>\frontend"
flutter pub get
flutter analyze
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 --dart-define=FCM_WEB_VAPID_KEY=YOUR_PUBLIC_VAPID_KEY
```

On a local Chrome Flutter demo, localhost notifications may require browser permission. The background worker and FastAPI server must remain running. Web background delivery depends on Chrome/OS settings and the service worker. Android requires its own SDK toolchain and on-device verification. Windows desktop background push is not implemented.

## Verification checklist

- Sign in as demo lawyer `lawyer1@smartcourt.demo`, password `DemoPass!2026`; test existing cases/search.
- Navigate Home → Invite new client. Invite a NEW email (not a demo email); copy the invite code.
- Sign out; choose Client → Create account; enter invited email and code. Sign in as lawyer again and search/select that registered client in Add Case.
- Sign in as client, open Home → Discover lawyers, choose Civil; confirm matched specialization is listed first and demo profiles are tagged.
- Reschedule/cancel a scheduled hearing; confirm case timeline, lawyer/client alerts, Google event change. Mark disposed only on a sample case; confirm no active upcoming hearing remains.
- Trigger `POST /api/v1/notifications/push-test` with an authorized account and verify browser notification. Run `python -m app.notifications.run_due_once` and verify due reminders without seeding duplicate records.
- Inspect `http://127.0.0.1:8000/health` and `/docs`. `python -m pytest -q` inside backend for full backend suite.

## Architecture and limitations

- Python FastAPI + SQLAlchemy; default SQLite; optional MySQL configuration. The demo seeder creates **100 synthetic cases** in a fresh database (`python -m seed.seed_demo`). Do NOT reseed an existing working database.
- Google Calendar synchronization is one-way **Smart Court Tracker → Google**. No official court database connection is active; integration endpoints are future readiness only.
- The legal assistant is informational and does not substitute for an advocate.
- Lawyer directory ranks category matches and demo tracked case counts, not verified legal successes. It does not offer automated lawyer hiring or unsolicited contact details.
- These are development conveniences. Production requires database migrations, dedicated job queue, HTTPS deployment, security audit, key management, background services, privacy compliance, rate limiting, robust retry/outbox semantics and real device testing.
- Excluded from package: actual data DB, secrets, credentials, virtual environments, build caches. Do not submit your private `.env` or Firebase Admin key.
