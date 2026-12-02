"""Google Calendar OAuth and event synchronization helpers.

Refresh tokens are encrypted at rest with FERNET_ENCRYPTION_KEY. Never log tokens.
"""
from __future__ import annotations

import httplib2
from datetime import datetime, timedelta, timezone
from cryptography.fernet import Fernet
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.config import settings
from app.models.entities import CalendarConnection, CalendarEvent, Case, CaseStatus, Hearing, HearingStatus, User

SCOPES = ["https://www.googleapis.com/auth/calendar.events"]

def _fernet() -> Fernet:
    if not settings.fernet_encryption_key:
        raise RuntimeError("FERNET_ENCRYPTION_KEY is not configured; calendar tokens cannot be stored safely")
    return Fernet(settings.fernet_encryption_key.encode())

def encrypt_token(token: str) -> str:
    return _fernet().encrypt(token.encode()).decode()

def decrypt_token(token: str) -> str:
    return _fernet().decrypt(token.encode()).decode()

def credentials_for(connection: CalendarConnection):
    from google.oauth2.credentials import Credentials
    return Credentials(
        token=None,
        refresh_token=decrypt_token(connection.encrypted_refresh_token or ""),
        token_uri="https://oauth2.googleapis.com/token",
        client_id=settings.google_client_id,
        client_secret=settings.google_client_secret,
        scopes=SCOPES,
    )

def sync_hearing_for_user(db: Session, user: User, hearing: Hearing, case: Case) -> str:
    """Sync one hearing to one user's Google Calendar.

    A cancelled/postponed/completed hearing removes any previously synced event.
    Successful event mappings are kept locally to avoid duplicates on resync.
    This is one-way application -> Google Calendar synchronization.
    """
    connection = db.scalar(select(CalendarConnection).where(
        CalendarConnection.user_id == user.id,
        CalendarConnection.provider == "google",
        CalendarConnection.is_enabled.is_(True),
    ))
    if not connection or not connection.encrypted_refresh_token:
        return "not_connected"
    if not settings.google_client_id or not settings.google_client_secret:
        return "not_configured"

    mapping = db.scalar(select(CalendarEvent).where(
        CalendarEvent.user_id == user.id, CalendarEvent.hearing_id == hearing.id,
    ))
    inactive = hearing.status != HearingStatus.scheduled or case.status in (CaseStatus.disposed, CaseStatus.closed)
    # No event exists for an inactive hearing. No Google API request is needed.
    if inactive and (not mapping or mapping.sync_status == "deleted"):
        return "no_event"

    from googleapiclient.discovery import build
    from googleapiclient.errors import HttpError
    from google_auth_httplib2 import AuthorizedHttp
    transport = AuthorizedHttp(credentials_for(connection), http=httplib2.Http(timeout=30))
    service = build("calendar", "v3", http=transport, cache_discovery=False)
    calendar_id = connection.calendar_id or "primary"

    if inactive:
        try:
            service.events().delete(calendarId=calendar_id, eventId=mapping.provider_event_id).execute()
        except HttpError as exc:
            if exc.resp.status not in (404, 410):
                raise
        # Marking this mapping deleted prevents stale events from being
        # considered current, while keeping a local audit trail.
        mapping.sync_status = "deleted"
        return "deleted"

    start_dt = datetime.combine(hearing.hearing_date, hearing.hearing_time)
    event = {
        "summary": f"Court hearing: {case.case_number}",
        "description": (f"{case.title}\nPurpose: {hearing.purpose}\n"
                        f"Courtroom: {hearing.courtroom or 'Not specified'}\n"
                        f"Smart Court Tracker case ID: {case.id}\n"
                        "Demo application information; verify with the court."),
        "start": {"dateTime": start_dt.isoformat(), "timeZone": settings.timezone},
        "end": {"dateTime": (start_dt + timedelta(hours=1)).isoformat(), "timeZone": settings.timezone},
        "reminders": {"useDefault": True},
    }
    if mapping and mapping.sync_status != "deleted":
        try:
            service.events().update(calendarId=calendar_id, eventId=mapping.provider_event_id, body=event).execute()
        except HttpError as exc:
            if exc.resp.status not in (404, 410):
                raise
            result = service.events().insert(calendarId=calendar_id, body=event).execute()
            mapping.provider_event_id = result["id"]
    else:
        result = service.events().insert(calendarId=calendar_id, body=event).execute()
        if mapping:
            mapping.provider_event_id = result["id"]
        else:
            mapping = CalendarEvent(hearing_id=hearing.id, user_id=user.id,
                                    provider_event_id=result["id"], sync_status="synced")
            db.add(mapping)
    mapping.sync_status = "synced"
    return "synced"
