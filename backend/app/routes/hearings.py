from datetime import datetime, timezone
from uuid import uuid4
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.database import get_db
from app.dependencies import get_current_user, require_roles
from app.models.entities import Case, Hearing, CaseTimeline, User, UserRole, HearingStatus, Notification, CaseStatus
from app.schemas.common import HearingCreate, HearingUpdate, HearingOut
from app.integrations.google_calendar import sync_hearing_for_user

router = APIRouter(prefix="/hearings", tags=["Hearings"])

def ensure_case_access(db: Session, case_id: int, user: User, edit: bool = False) -> Case:
    case = db.get(Case, case_id)
    if not case or (user.role == UserRole.lawyer and case.lawyer_id != user.id) or (user.role == UserRole.client and case.client_id != user.id):
        raise HTTPException(status_code=404, detail="Case not found")
    if edit and user.role not in (UserRole.lawyer, UserRole.admin):
        raise HTTPException(status_code=403, detail="Only the assigned lawyer or an administrator can change hearings")
    return case

def notify_case_parties(db: Session, case: Case, hearing: Hearing, title: str, body: str, event: str):
    for recipient_id in {case.lawyer_id, case.client_id}:
        db.add(Notification(recipient_user_id=recipient_id, case_id=case.id, hearing_id=hearing.id, title=title, body=body, event_key=f"hearing:{hearing.id}:{event}:{uuid4().hex}:user:{recipient_id}", delivery_status="pending"))

@router.get("", response_model=list[HearingOut])
def list_hearings(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    if user.role == UserRole.admin:
        stmt = select(Hearing)
    elif user.role == UserRole.lawyer:
        stmt = select(Hearing).join(Case).where(Case.lawyer_id == user.id)
    else:
        stmt = select(Hearing).join(Case).where(Case.client_id == user.id)
    return list(db.scalars(stmt.order_by(Hearing.hearing_date, Hearing.hearing_time)).all())

@router.post("/case/{case_id}", response_model=HearingOut, status_code=201)
def create_hearing(case_id: int, payload: HearingCreate, db: Session = Depends(get_db), user: User = Depends(require_roles("lawyer", "admin"))):
    case = ensure_case_access(db, case_id, user, edit=True)
    if case.status in (CaseStatus.disposed, CaseStatus.closed):
        raise HTTPException(status_code=409, detail="Cannot schedule a hearing for a concluded case")
    hearing = Hearing(case_id=case.id, **payload.model_dump(), update_source="manual")
    db.add(hearing)
    db.flush()
    db.add(CaseTimeline(case_id=case.id, actor_user_id=user.id, event_type="hearing_scheduled", message=f"Hearing scheduled for {hearing.hearing_date} at {hearing.hearing_time}"))
    notify_case_parties(db, case, hearing, "New hearing scheduled", f"A hearing for {case.case_number} is scheduled on {hearing.hearing_date} at {hearing.hearing_time}.", "created")
    for party_id in {case.lawyer_id, case.client_id}:
        party = db.get(User, party_id)
        try:
            if party:
                sync_hearing_for_user(db, party, hearing, case)
        except Exception:
            # Calendar sync failure must not block saving the court hearing.
            pass
    db.commit()
    db.refresh(hearing)
    return hearing

@router.patch("/{hearing_id}", response_model=HearingOut)
def update_hearing(hearing_id: int, payload: HearingUpdate, db: Session = Depends(get_db), user: User = Depends(require_roles("lawyer", "admin"))):
    hearing = db.get(Hearing, hearing_id)
    if not hearing:
        raise HTTPException(status_code=404, detail="Hearing not found")
    case = ensure_case_access(db, hearing.case_id, user, edit=True)
    old_date, old_time, old_status = hearing.hearing_date, hearing.hearing_time, hearing.status
    changes = payload.model_dump(exclude_unset=True)
    for key, value in changes.items():
        setattr(hearing, key, value)
    hearing.update_source = "manual"
    if changes:
        # An unsent reminder for the old date/time must never be delivered
        # after a hearing is moved, cancelled, postponed or completed.
        reminder_prefix = f"hearing:{hearing.id}:reminder:%"
        pending_old = db.scalars(select(Notification).where(
            Notification.hearing_id == hearing.id,
            Notification.event_key.like(reminder_prefix),
            Notification.delivery_status.in_(["pending", "stored"]),
        )).all()
        for reminder in pending_old:
            reminder.delivery_status = "superseded"
    if changes:
        db.add(CaseTimeline(case_id=case.id, actor_user_id=user.id, event_type="hearing_updated", message="Hearing details updated", old_value=f"{old_date} {old_time} ({old_status.value})", new_value=f"{hearing.hearing_date} {hearing.hearing_time} ({hearing.status.value})"))
        event = "cancelled" if hearing.status == HearingStatus.cancelled else "updated"
        title = "Hearing cancelled" if event == "cancelled" else "Hearing updated"
        body = f"The hearing for {case.case_number} has been cancelled." if event == "cancelled" else f"The hearing for {case.case_number} is now {hearing.hearing_date} at {hearing.hearing_time}."
        notify_case_parties(db, case, hearing, title, body, f"{event}:{int(datetime.now(timezone.utc).timestamp())}")
    if changes:
        for party_id in {case.lawyer_id, case.client_id}:
            party = db.get(User, party_id)
            try:
                if party:
                    sync_hearing_for_user(db, party, hearing, case)
            except Exception:
                # Calendar sync failure must not block saving the court hearing.
                pass
    db.commit()
    db.refresh(hearing)
    return hearing
