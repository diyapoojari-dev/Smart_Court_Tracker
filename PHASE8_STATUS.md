# Phase 8 — Automated Hearing Reminders and Notification Reliability

This phase builds on Phase 7. Existing lawyer/client and hearing workflows remain in place.

## Implemented

- Case hearing create/update/cancel continues to generate a notification for each linked lawyer/client.
- When a hearing is changed, *undelivered* (pending or locally stored) reminder notifications for its old schedule are marked `superseded`, and no longer appear in the alerts inbox. Already delivered OS-level push notifications cannot be retracted.
- Reminder generation remains idempotent (one per linked party per hearing/trigger date).
- Scheduled reminders are generated only for hearings with `scheduled` status on today/tomorrow; same-day reminders are not created after their scheduled time has passed.
- With Firebase unconfigured, the worker records pending alerts as `stored` for in-app access rather than treating them as delivered push messages or repeatedly attempting unconfigured delivery.
- Added `python -m app.notifications.run_due_once`, a local developer command that processes reminders and pending alerts once *without requiring Redis or a running Celery worker*. It does not schedule ongoing checks.
- Added four regression tests (total 13 backend tests passing in the build environment).

## Run locally

From backend/ in an active virtual environment:

```powershell
python -m uvicorn app.main:app --reload
```

The Flutter web frontend can be launched separately from frontend/:

```powershell
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

For a one-time reminder demonstration, create or reschedule a **scheduled** hearing to later today or tomorrow, then open another backend terminal and run:

```powershell
python -m app.notifications.run_due_once
```

Reload the Alerts tab while logged in as the assigned lawyer or client. Check that both see the matching notification. Re-run the command: duplicate reminder rows should not be created. If the hearing is cancelled or rescheduled, the old undelivered reminder disappears from inbox results and both parties receive a change notification after refreshing. When running the demo repeatedly, note that reminder uniqueness depends on the hearing and calendar date.

For periodic background execution, start Redis (e.g. via Docker), then:

```powershell
celery -A app.worker.celery_app worker --loglevel=INFO --pool=solo
celery -A app.worker.celery_app beat --loglevel=INFO
```

The worker runs the check every 60 seconds. A running worker/backend and active server are required for ongoing reminders. FCM push requires valid Firebase credentials and mobile device tokens.

## Testing, scope and known limitations

- `python -m pytest -q tests` — 13 tests passed.
- Python modules compile; ZIP integrity verified.
- Flutter build and live web/mobile notifications **not tested here** (Flutter SDK not available in this build environment).
- Background FCM delivery on real Android/iOS devices **not verified**; needs configured Firebase project, connected device and permission.
- Windows push while app is closed is **not implemented**.
- Google Calendar sync is best-effort and needs a separate end-to-end OAuth test with credentials.
- Reminder checking is currently calendar-day based (tomorrow and same day), not an exact user-configurable time before hearing. Workers may generate a same-day notification at any time before the hearing when started late.
- The remaining Phase 7 client-search / case registration issue reported by the user is **not fixed** in Phase 8. Continue to track it before declaring the application complete.
- Demo cases are synthetic; this is not an official court integration.
