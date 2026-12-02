
"""
Smart Court Tracker - Firebase Cloud Messaging delivery.

Supports Android, iOS and Web FCM device tokens.
Uses a Firebase Admin service account on the backend.
"""

import logging
import os
from functools import lru_cache
from pathlib import Path

from app.config import settings

logger = logging.getLogger(__name__)


@lru_cache(maxsize=1)
def firebase_app():
    """
    Initialize Firebase Admin once.

    Credentials may come from:
    1. FIREBASE_CREDENTIALS_PATH in backend configuration.
    2. GOOGLE_APPLICATION_CREDENTIALS environment variable.

    Returns None when no credentials are configured.
    """

    configured_path = (
        settings.firebase_credentials_path
        or os.environ.get("GOOGLE_APPLICATION_CREDENTIALS")
    )

    if not configured_path:
        logger.warning(
            "Firebase push disabled: no server credentials configured."
        )
        return None

    try:
        import firebase_admin
        from firebase_admin import credentials

    except ImportError:
        logger.error(
            "firebase-admin is missing. "
            "Install it with: python -m pip install firebase-admin"
        )
        return None

    try:
        return firebase_admin.get_app()

    except ValueError:
        pass

    path = Path(configured_path).expanduser()

    if not path.is_file():
        logger.error(
            "Firebase credentials file does not exist: %s",
            path,
        )
        return None

    try:
        credential = credentials.Certificate(str(path))

        app = firebase_admin.initialize_app(
            credential,
            options={"httpTimeout": 30},
        )

        logger.info(
            "Firebase Admin initialized successfully."
        )

        return app

    except Exception:
        logger.exception(
            "Firebase Admin initialization failed."
        )
        return None


def send_push(
    token: str,
    title: str,
    body: str,
    data: dict | None = None,
) -> bool:
    """
    Send one FCM notification to a registered device.

    Returns True when FCM accepts the message.
    Returns False if Firebase is unavailable.

    Raises a Firebase exception if message delivery fails.
    The calling worker handles retries and logging.
    """

    app = firebase_app()

    if app is None:
        logger.warning(
            "Push skipped because Firebase is not configured."
        )
        return False

    if not token or not token.strip():
        logger.warning("Push skipped: empty device token.")
        return False

    from firebase_admin import messaging

    payload = {
        str(key): str(value)
        for key, value in (data or {}).items()
    }

    message = messaging.Message(
        token=token.strip(),
        notification=messaging.Notification(
            title=title,
            body=body,
        ),
        data=payload,
        android=messaging.AndroidConfig(
            priority="high",
            notification=messaging.AndroidNotification(
                channel_id="court_updates",
            ),
        ),
        webpush=messaging.WebpushConfig(
            notification=messaging.WebpushNotification(
                title=title,
                body=body,
            ),
        ),
    )

    # FCM message IDs are returned after successful acceptance.
    message_id = messaging.send(message, app=app)

    logger.info(
        "FCM accepted message: %s",
        message_id,
    )

    return True
