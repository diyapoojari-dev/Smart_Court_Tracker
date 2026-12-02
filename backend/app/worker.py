
"""
Smart Court Tracker
Automatic hearing reminders and Firebase push delivery.

Processes scheduled hearing reminders for lawyers and clients.
Supports Android, iOS, and Web FCM device tokens.
"""

import logging
from datetime import datetime, timezone

from celery import Celery
from sqlalchemy import select

from app.config import settings
from app.database import SessionLocal
from app.models.entities import DeviceToken, Notification
from app.notifications.delivery import send_push, firebase_app
from app.notifications.scheduling import create_due_reminder_rows


logger = logging.getLogger(__name__)


# --------------------------------------------------
# 1. Celery configuration
# --------------------------------------------------

celery_app = Celery(
    "smart_court_tracker",
    broker=settings.redis_url,
    backend=settings.redis_url,
)

celery_app.conf.update(
    timezone=settings.timezone,
    enable_utc=True,
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",
    task_track_started=True,
    beat_schedule={
        "process-hearing-reminders-every-minute": {
            "task": "notifications.process_due",
            "schedule": 60.0,
        },
        "reconcile-google-calendars-every-fifteen-minutes": {
            "task": "calendar.reconcile",
            "schedule": 900.0,
        },
    },
)


# --------------------------------------------------
# 2. Automatically process hearing reminders
# --------------------------------------------------

@celery_app.task(name="notifications.process_due")
def process_due_notifications():

    # Create reminder records for hearings that are due.
    created = create_due_reminder_rows()

    db = SessionLocal()

    notifications_sent = 0
    devices_sent = 0
    failed_devices = 0

    try:
        pending = list(
            db.scalars(
                select(Notification)
                .where(
                    Notification.delivery_status.in_(["pending", "stored"])
                )
                .order_by(Notification.created_at)
                .limit(250)
            ).all()
        )

        push_enabled = firebase_app() is not None

        for item in pending:

            # Keep notifications available inside the app
            # when Firebase is not configured.
            if not push_enabled:
                item.delivery_status = "stored"
                continue

            # Find devices belonging to this notification's
            # intended recipient, including Chrome.
            tokens = list(
                db.scalars(
                    select(DeviceToken).where(
                        DeviceToken.user_id ==
                        item.recipient_user_id,
                        DeviceToken.is_active.is_(True),
                        DeviceToken.platform.in_(
                            ["android", "ios", "web"]
                        ),
                    )
                ).all()
            )

            if not tokens:
                item.delivery_status = "stored"
                continue

            delivered = False

            for device in tokens:
                try:
                    success = send_push(
                        device.token,
                        item.title,
                        item.body,
                        {
                            "notification_id": str(item.id),
                            "case_id": str(item.case_id or ""),
                        },
                    )

                    if success:
                        delivered = True
                        devices_sent += 1
                    else:
                        failed_devices += 1

                except Exception:
                    logger.exception(
                        "FCM delivery failed for "
                        "notification %s",
                        item.id,
                    )
                    failed_devices += 1

            if delivered:
                item.delivery_status = "sent"
                item.sent_at = datetime.now(timezone.utc)
                notifications_sent += 1

            # If FCM is configured but no device accepted the message,
            # leave it pending. This is a best-effort queue; for production
            # use per-device delivery records and retry/backoff.


        db.commit()

    except Exception:
        db.rollback()
        logger.exception(
            "Automatic reminder processing failed"
        )
        raise

    finally:
        db.close()

    return {
        "reminders_created": created,
        "notifications_sent": notifications_sent,
        "devices_sent": devices_sent,
        "failed_devices": failed_devices,
    }


# --------------------------------------------------
# 3. Automatic Google Calendar synchronization
# --------------------------------------------------

@celery_app.task(name="calendar.reconcile")
def reconcile_google_calendars():

    from app.integrations.reconcile import reconcile_calendars

    with SessionLocal() as db:
        return reconcile_calendars(db)
