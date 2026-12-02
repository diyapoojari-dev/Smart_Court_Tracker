"""Idempotently create persistent notifications for hearings today and tomorrow."""
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo
from app.config import settings
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from app.database import SessionLocal
from app.models.entities import Case, CaseStatus, Hearing, HearingStatus, Notification

def create_due_reminder_rows(now: datetime | None = None) -> int:
    local_tz = ZoneInfo(settings.timezone)
    now = now or datetime.now(local_tz)
    if now.tzinfo is None:
        now = now.replace(tzinfo=local_tz)
    now = now.astimezone(local_tz)
    today = now.date()
    tomorrow = today + timedelta(days=1)
    created = 0
    db = SessionLocal()
    try:
        hearings = db.scalars(select(Hearing).join(Case).where(
            Hearing.status == HearingStatus.scheduled,
            Case.status.notin_([CaseStatus.disposed, CaseStatus.closed]),
            Hearing.hearing_date.in_([today, tomorrow])
        )).all()
        for hearing in hearings:
            # Do not generate a same-day reminder after its hearing has begun.
            if hearing.hearing_date == today and hearing.hearing_time <= now.time().replace(tzinfo=None):
                continue
            case = hearing.case
            kind = "today" if hearing.hearing_date == today else "tomorrow"
            title = "Today's hearing" if kind == "today" else "Hearing reminder for tomorrow"
            body = f"{case.case_number} has a hearing {kind} at {hearing.hearing_time}."
            for recipient_id in {case.lawyer_id, case.client_id}:
                key = f"hearing:{hearing.id}:reminder:{kind}:{today}:user:{recipient_id}"
                if db.scalar(select(Notification.id).where(Notification.event_key == key)):
                    continue
                db.add(Notification(recipient_user_id=recipient_id, case_id=case.id, hearing_id=hearing.id, title=title, body=body, event_key=key, scheduled_for=now, delivery_status="pending"))
                created += 1
        try:
            db.commit()
        except IntegrityError:
            db.rollback()
            return 0
        return created
    finally:
        db.close()
