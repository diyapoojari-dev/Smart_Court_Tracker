"""Reconcile all authorized Google Calendar connections with stored hearings.

Run once: python -m app.integrations.reconcile
Celery beat can run the same operation periodically (requires Google credentials).
Only case participants' own calendars are updated. This is one-way synchronization.
"""
from datetime import datetime
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.models.entities import CalendarConnection, CalendarEvent, Case, Hearing, User
from app.integrations.google_calendar import sync_hearing_for_user


def reconcile_calendars(db: Session, today=None) -> dict:
    today = today or datetime.now().date()
    connections = db.scalars(select(CalendarConnection).where(
        CalendarConnection.provider == "google",
        CalendarConnection.is_enabled.is_(True),
        CalendarConnection.encrypted_refresh_token.is_not(None),
    )).all()
    results = {"connections": len(connections), "synced": 0, "removed": 0, "failed": 0}
    for connection in connections:
        user = db.get(User, connection.user_id)
        if user is None or not user.is_active:
            continue
        # Never sync another user's private cases based on an unrelated mapping.
        cases = db.scalars(select(Case).where(
            (Case.lawyer_id == user.id) | (Case.client_id == user.id)
        )).all()
        for case in cases:
            hearings = db.scalars(select(Hearing).where(
                Hearing.case_id == case.id,
                (Hearing.hearing_date >= today) |
                Hearing.id.in_(select(CalendarEvent.hearing_id).where(CalendarEvent.user_id == user.id)),
            )).all()
            for hearing in hearings:
                try:
                    result = sync_hearing_for_user(db, user, hearing, case)
                    if result == "synced":
                        results["synced"] += 1
                    elif result == "deleted":
                        results["removed"] += 1
                    db.commit()
                except Exception:
                    # A single expired/revoked Google connection must not stop
                    # another user's synchronization. Avoid logging tokens.
                    db.rollback()
                    results["failed"] += 1
    return results


if __name__ == "__main__":
    from app.database import SessionLocal
    with SessionLocal() as session:
        print(reconcile_calendars(session))
