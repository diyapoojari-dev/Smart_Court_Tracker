"""Local demo helper: process due reminders once without starting Redis/Celery beat.

Run from backend/: python -m app.notifications.run_due_once
Scheduled production delivery still requires an always-on worker and broker.
"""
from app.worker import process_due_notifications

if __name__ == "__main__":
    print(process_due_notifications.run())
