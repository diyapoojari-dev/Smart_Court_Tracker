# Phase 8 local reminder demo

From the `backend` directory with `.venv` activated and dependencies installed:

```powershell
python -m app.notifications.run_due_once
```

This single command creates any due reminders (scheduled hearings later today/tomorrow), handles pending alerts, and exits. It does not require Redis; see `PHASE8_STATUS.md` for the full worker/beat instructions. Without Firebase credentials, alerts are still saved to the user's in-app inbox.

For automatic once-per-minute processing, start Redis, Celery worker and Celery beat as documented in `README.md`.
