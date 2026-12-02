from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import or_, select
from sqlalchemy.orm import Session
from app.database import get_db
from app.dependencies import get_current_user, require_roles
from app.models.entities import Case, CaseTimeline, User, UserRole, CaseStatus, Court, Hearing, HearingStatus, Notification
from app.integrations.google_calendar import sync_hearing_for_user
from uuid import uuid4
from app.schemas.common import CaseCreate, CaseOut, CaseStatusUpdate

router = APIRouter(prefix="/cases", tags=["Cases"])

def visible_case_query(user: User):
    if user.role == UserRole.admin:
        return select(Case)
    if user.role == UserRole.lawyer:
        return select(Case).where(Case.lawyer_id == user.id)
    return select(Case).where(Case.client_id == user.id)

@router.get("", response_model=list[CaseOut])
def list_cases(search: str | None = None, status_filter: CaseStatus | None = Query(default=None, alias="status"), db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    stmt = visible_case_query(user)
    if search:
        term = f"%{search.strip()}%"
        stmt = stmt.where(or_(Case.case_number.ilike(term), Case.title.ilike(term), Case.category.ilike(term)))
    if status_filter:
        stmt = stmt.where(Case.status == status_filter)
    return list(db.scalars(stmt.order_by(Case.updated_at.desc())).all())

@router.post("", response_model=CaseOut, status_code=201)
def create_case(payload: CaseCreate, db: Session = Depends(get_db), lawyer: User = Depends(require_roles("lawyer"))):
    client = db.get(User, payload.client_id)
    if not client or client.role != UserRole.client or not client.is_active:
        raise HTTPException(status_code=404, detail="Client account not found")
    if not db.get(Court, payload.court_id):
        raise HTTPException(status_code=404, detail="Court not found")
    if db.scalar(select(Case.id).where(Case.case_number == payload.case_number)):
        raise HTTPException(status_code=409, detail="Case number already exists")
    case = Case(**payload.model_dump(), lawyer_id=lawyer.id)
    db.add(case)
    db.flush()
    db.add(CaseTimeline(case_id=case.id, actor_user_id=lawyer.id, event_type="case_created", message="Case registered", source="application"))
    db.commit()
    db.refresh(case)
    return case

@router.get("/{case_id}", response_model=CaseOut)
def get_case(case_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    case = db.scalar(visible_case_query(user).where(Case.id == case_id))
    if not case:
        raise HTTPException(status_code=404, detail="Case not found")
    return case

@router.patch("/{case_id}/status", response_model=CaseOut)
def update_case_status(case_id: int, payload: CaseStatusUpdate, db: Session = Depends(get_db), lawyer: User = Depends(require_roles("lawyer", "admin"))):
    case = db.get(Case, case_id)
    if not case or (lawyer.role == UserRole.lawyer and case.lawyer_id != lawyer.id):
        raise HTTPException(status_code=404, detail="Case not found")
    old = case.status.value
    case.status = payload.status
    if payload.status in (CaseStatus.disposed, CaseStatus.closed):
        scheduled = db.scalars(select(Hearing).where(Hearing.case_id == case.id, Hearing.status == HearingStatus.scheduled)).all()
        for hearing in scheduled:
            hearing.status = HearingStatus.cancelled
            for row in db.scalars(select(Notification).where(Notification.hearing_id == hearing.id, Notification.delivery_status.in_(["pending", "stored"]), Notification.event_key.like("%:reminder:%"))).all():
                row.delivery_status = "superseded"
            for party_id in {case.lawyer_id, case.client_id}:
                db.add(Notification(recipient_user_id=party_id, case_id=case.id, hearing_id=hearing.id, title="Case concluded", body=f"{case.case_number} has been marked {payload.status.value}; its upcoming hearing is no longer scheduled.", event_key=f"case:{case.id}:closed:{hearing.id}:{uuid4().hex}:user:{party_id}", delivery_status="pending"))
                try:
                    party = db.get(User, party_id)
                    if party:
                        sync_hearing_for_user(db, party, hearing, case)
                except Exception:
                    pass  # Background reconciliation can retry calendar updates.
    db.add(CaseTimeline(case_id=case.id, actor_user_id=lawyer.id, event_type="status_changed", message=f"Case status changed from {old} to {payload.status.value}", old_value=old, new_value=payload.status.value))
    db.commit()
    db.refresh(case)
    return case


@router.get("/{case_id}/timeline")
def get_case_timeline(case_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    case = db.scalar(visible_case_query(user).where(Case.id == case_id))
    if not case:
        raise HTTPException(status_code=404, detail="Case not found")
    events = db.scalars(select(CaseTimeline).where(CaseTimeline.case_id == case_id).order_by(CaseTimeline.created_at.asc())).all()
    return [{"id": event.id, "event_type": event.event_type, "message": event.message, "created_at": event.created_at, "old_value": event.old_value, "new_value": event.new_value} for event in events]
