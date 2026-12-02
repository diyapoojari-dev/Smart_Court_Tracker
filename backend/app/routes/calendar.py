from datetime import datetime, timedelta, timezone
import base64
import hashlib
import hmac
from fastapi import APIRouter, Depends, HTTPException, Query
from jwt import encode, decode, InvalidTokenError
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.config import settings
from app.database import get_db
from app.dependencies import get_current_user
from app.integrations.google_calendar import SCOPES, encrypt_token, sync_hearing_for_user
from app.models.entities import CalendarConnection, Case, CalendarEvent, Hearing, HearingStatus, User, UserRole

router = APIRouter(prefix="/calendar", tags=["Calendar"])


def _pkce_verifier(state: str) -> str:
    """Recreate an unpredictable PKCE verifier across authorization and callback.

    Stateless flow: verifier is a secret-keyed HMAC of the signed, short-lived
    OAuth state. Its secret is never placed in the redirect URL.
    """
    digest = hmac.new(
        settings.secret_key.encode("utf-8"),
        b"smartcourt-google-calendar-pkce-v1:" + state.encode("utf-8"),
        hashlib.sha256,
    ).digest()
    return base64.urlsafe_b64encode(digest).decode("ascii").rstrip("=")

@router.get("/status")
def calendar_status(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    row = db.scalar(select(CalendarConnection).where(CalendarConnection.user_id == user.id, CalendarConnection.provider == "google"))
    return {"connected": bool(row and row.is_enabled), "provider": "google", "calendar_id": row.calendar_id if row else None}

@router.post("/connect")
def calendar_connect(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    if not settings.google_client_id or not settings.google_client_secret or not settings.google_redirect_uri or not settings.fernet_encryption_key:
        raise HTTPException(status_code=503, detail="Google Calendar is not configured. Set Google OAuth credentials, redirect URI and encryption key in backend/.env.")
    state = encode({"sub": str(user.id), "exp": datetime.now(timezone.utc) + timedelta(minutes=10)}, settings.secret_key, algorithm="HS256")
    from google_auth_oauthlib.flow import Flow
    flow = Flow.from_client_config({"web":{"client_id":settings.google_client_id,"client_secret":settings.google_client_secret,"auth_uri":"https://accounts.google.com/o/oauth2/auth","token_uri":"https://oauth2.googleapis.com/token","redirect_uris":[settings.google_redirect_uri]}}, scopes=SCOPES, state=state, code_verifier=_pkce_verifier(state), autogenerate_code_verifier=False)
    flow.redirect_uri = settings.google_redirect_uri
    url, _ = flow.authorization_url(access_type="offline", include_granted_scopes="true", prompt="consent")
    return {"authorization_url": url}

@router.get("/callback")
def calendar_callback(code: str, state: str, db: Session = Depends(get_db)):
    try:
        claims = decode(state, settings.secret_key, algorithms=["HS256"])
        user_id = int(claims["sub"])
    except (InvalidTokenError, ValueError, KeyError):
        raise HTTPException(status_code=400, detail="Invalid or expired calendar authorization state")
    if not settings.google_client_id or not settings.google_client_secret or not settings.google_redirect_uri or not settings.fernet_encryption_key:
        raise HTTPException(status_code=503, detail="Google Calendar is not configured")
    from google_auth_oauthlib.flow import Flow
    flow = Flow.from_client_config({"web":{"client_id":settings.google_client_id,"client_secret":settings.google_client_secret,"auth_uri":"https://accounts.google.com/o/oauth2/auth","token_uri":"https://oauth2.googleapis.com/token","redirect_uris":[settings.google_redirect_uri]}}, scopes=SCOPES, state=state, code_verifier=_pkce_verifier(state), autogenerate_code_verifier=False)
    flow.redirect_uri = settings.google_redirect_uri
    flow.fetch_token(code=code)
    credentials = flow.credentials
    if not credentials.refresh_token:
        raise HTTPException(status_code=400, detail="Google did not return a refresh token. Revoke app access in Google Account settings and reconnect.")
    row = db.scalar(select(CalendarConnection).where(CalendarConnection.user_id == user_id, CalendarConnection.provider == "google"))
    if not row:
        row = CalendarConnection(user_id=user_id, provider="google")
        db.add(row)
    row.encrypted_refresh_token = encrypt_token(credentials.refresh_token)
    row.calendar_id = "primary"
    row.is_enabled = True
    db.commit()
    return {"message": "Google Calendar connected. Return to Smart Court Tracker and run Sync calendar."}

@router.post("/sync")
def sync_calendar(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    connection = db.scalar(select(CalendarConnection).where(CalendarConnection.user_id == user.id, CalendarConnection.provider == "google", CalendarConnection.is_enabled.is_(True)))
    if not connection:
        raise HTTPException(status_code=409, detail="Connect Google Calendar first")
    if user.role == UserRole.admin:
        # Never copy every user's private court schedule into an administrator's calendar.
        cases = db.scalars(select(Case).where((Case.lawyer_id == user.id) | (Case.client_id == user.id))).all()
    elif user.role == UserRole.lawyer:
        cases = db.scalars(select(Case).where(Case.lawyer_id == user.id)).all()
    else:
        cases = db.scalars(select(Case).where(Case.client_id == user.id)).all()
    count, removed, failures = 0, 0, []
    for case in cases:
        # Include historical events with mappings so old events can be removed
        # after cancellation/postponement even if the hearing date has passed.
        hearings = db.scalars(select(Hearing).where(
            Hearing.case_id == case.id,
            (Hearing.hearing_date >= datetime.now().date()) |
            Hearing.id.in_(select(CalendarEvent.hearing_id).where(CalendarEvent.user_id == user.id)),
        )).all()
        for hearing in hearings:
            try:
                result = sync_hearing_for_user(db, user, hearing, case)
                if result == "synced": count += 1
                elif result == "deleted": removed += 1
            except Exception as exc:
                failures.append(f"hearing {hearing.id}: {type(exc).__name__}")
    db.commit()
    return {"synced": count, "removed": removed, "failed": failures}

@router.delete("/disconnect")
def disconnect_calendar(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    row = db.scalar(select(CalendarConnection).where(CalendarConnection.user_id == user.id, CalendarConnection.provider == "google"))
    if row:
        row.is_enabled = False
        row.encrypted_refresh_token = None
        db.commit()
    return {"connected": False}
