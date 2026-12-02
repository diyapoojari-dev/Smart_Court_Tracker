
"""
Smart Court Tracker
Notification API and Firebase Cloud Messaging.

Features:
- List notifications for the signed-in user
- Register Android, iOS and Web FCM device tokens
- Mark notifications as read
- Send a Firebase test push notification
"""

import logging
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from firebase_admin import messaging

from app.database import get_db
from app.dependencies import get_current_user
from app.models.entities import DeviceToken, Notification, User
from app.schemas.common import DeviceTokenCreate, NotificationOut

# Reuse the SAME Firebase initialization as the reminder worker.
from app.notifications.delivery import firebase_app


router = APIRouter(
    prefix="/notifications",
    tags=["Notifications"],
)

logger = logging.getLogger(__name__)


# --------------------------------------------------
# 1. List notifications
# --------------------------------------------------

@router.get(
    "",
    response_model=list[NotificationOut],
)
def list_notifications(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    statement = (
        select(Notification)
        .where(
            Notification.recipient_user_id == user.id,
            Notification.delivery_status != "superseded",
        )
        .order_by(Notification.created_at.desc())
    )

    return list(db.scalars(statement).all())


# --------------------------------------------------
# 2. Register device token
# --------------------------------------------------

@router.post("/devices", status_code=204)
def register_device(
    payload: DeviceTokenCreate,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    token = payload.token.strip()
    platform = payload.platform.lower().strip()

    if not token:
        raise HTTPException(
            status_code=400,
            detail="Device token cannot be empty",
        )

    if platform not in ("android", "ios", "web"):
        raise HTTPException(
            status_code=400,
            detail="Unsupported platform",
        )

    now = datetime.now(timezone.utc)

    # A device token must not stay active for another
    # account when a different user signs in.
    existing_devices = list(
        db.scalars(
            select(DeviceToken).where(
                DeviceToken.token == token
            )
        ).all()
    )

    current_device = None

    for device in existing_devices:
        if device.user_id == user.id:
            current_device = device
        else:
            device.is_active = False

    if current_device is not None:
        current_device.platform = platform
        current_device.is_active = True
        current_device.last_seen_at = now
    else:
        db.add(
            DeviceToken(
                user_id=user.id,
                token=token,
                platform=platform,
                is_active=True,
                last_seen_at=now,
            )
        )

    db.commit()


# --------------------------------------------------
# 3. Mark notification as read
# --------------------------------------------------

from pydantic import BaseModel, Field

class DeviceUnregister(BaseModel):
    token: str = Field(min_length=20, max_length=512)

@router.delete("/devices", status_code=204)
def unregister_device(payload: DeviceUnregister, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    for device in db.scalars(select(DeviceToken).where(DeviceToken.user_id == user.id, DeviceToken.token == payload.token)).all():
        device.is_active = False
    db.commit()


@router.patch(
    "/{notification_id}/read",
    response_model=NotificationOut,
)
def mark_notification_read(
    notification_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    notification = db.scalar(
        select(Notification).where(
            Notification.id == notification_id,
            Notification.recipient_user_id == user.id,
        )
    )

    if notification is None:
        raise HTTPException(
            status_code=404,
            detail="Notification not found",
        )

    notification.read_at = datetime.now(timezone.utc)

    db.commit()
    db.refresh(notification)

    return notification


# --------------------------------------------------
# 4. Firebase push notification test
# --------------------------------------------------

@router.post("/push-test")
def send_test_push(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    # Uses service account credentials configured
    # through FIREBASE_CREDENTIALS_PATH.
    app = firebase_app()

    if app is None:
        raise HTTPException(
            status_code=503,
            detail=(
                "Firebase Admin is not configured. "
                "Check FIREBASE_CREDENTIALS_PATH."
            ),
        )

    # Read the signed-in user's registered devices only.
    devices = list(
        db.scalars(
            select(DeviceToken).where(
                DeviceToken.user_id == user.id,
                DeviceToken.is_active.is_(True),
            )
        ).all()
    )

    if not devices:
        raise HTTPException(
            status_code=404,
            detail=(
                "No active device is registered. "
                "Sign in to Smart Court Tracker again "
                "and allow notifications."
            ),
        )

    sent = 0
    failed = 0

    for device in devices:
        try:
            message = messaging.Message(
                token=device.token,
                notification=messaging.Notification(
                    title="Smart Court Tracker",
                    body=(
                        "Test notification received. "
                        "Your device is connected."
                    ),
                ),
                data={
                    "type": "test",
                    "title": "Smart Court Tracker",
                    "body": "Test notification received.",
                },
            )

            # Send using the correctly configured Firebase app.
            message_id = messaging.send(
                message,
                app=app,
            )

            logger.info(
                "FCM accepted test message %s for user %s",
                message_id,
                user.id,
            )

            sent += 1

        except (
            messaging.UnregisteredError,
            messaging.SenderIdMismatchError,
        ):
            # Invalid tokens should not be retried.
            device.is_active = False
            failed += 1

            logger.warning(
                "Deactivated invalid FCM token for user %s",
                user.id,
            )

        except Exception:
            logger.exception(
                "FCM test delivery failed for user %s",
                user.id,
            )
            failed += 1

    db.commit()

    return {
        "message": "Test push attempt completed",
        "registered_devices": len(devices),
        "sent": sent,
        "failed": failed,
    }
