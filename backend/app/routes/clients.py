from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, EmailStr
from datetime import datetime, timedelta, timezone
from hashlib import sha256
from secrets import token_urlsafe
from sqlalchemy import func
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.database import get_db
from app.dependencies import require_roles
from app.models.entities import Case, User, UserRole, LawyerProfile, ClientInvitation, CaseStatus
from app.schemas.common import ClientOut

router = APIRouter(prefix="/clients", tags=["Clients"])

@router.get("", response_model=list[ClientOut])
def list_my_clients(db: Session = Depends(get_db), lawyer: User = Depends(require_roles("lawyer"))):
    """Only clients connected to cases assigned to this lawyer are returned."""
    client_ids = select(Case.client_id).where(Case.lawyer_id == lawyer.id).distinct()
    stmt = select(User).where(User.id.in_(client_ids), User.role == UserRole.client).order_by(User.name)
    return list(db.scalars(stmt).all())


class InvitationRequest(BaseModel):
    email: EmailStr


@router.post("/invitations", status_code=201)
def create_invitation(payload: InvitationRequest, db: Session = Depends(get_db), lawyer: User = Depends(require_roles("lawyer"))):
    """Generate a short-lived single-use code for manual sharing. No email is sent."""
    email = payload.email.lower()
    if db.scalar(select(User.id).where(User.email == email)):
        raise HTTPException(status_code=409, detail="This email already has an account; use client search instead")
    token = token_urlsafe(24)
    expires = datetime.now(timezone.utc) + timedelta(days=7)
    invitation = ClientInvitation(lawyer_id=lawyer.id, email=email, code_hash=sha256(token.encode()).hexdigest(), expires_at=expires)
    db.add(invitation)
    db.commit()
    return {"invitation_code": token, "email": email, "expires_at": expires.isoformat(), "instructions": "Share this code privately with the invited client. They enter it when creating a client account. This demo does not send emails automatically."}


@router.get("/invitations")
def list_invitations(db: Session = Depends(get_db), lawyer: User = Depends(require_roles("lawyer"))):
    rows = db.scalars(select(ClientInvitation).where(ClientInvitation.lawyer_id == lawyer.id).order_by(ClientInvitation.created_at.desc()).limit(50)).all()
    return [{"id": row.id, "email": row.email, "expires_at": row.expires_at.isoformat(), "accepted": row.accepted_at is not None} for row in rows]


@router.get("/lawyers/discover")
def discover_lawyers(category: str | None = Query(default=None, max_length=100), db: Session = Depends(get_db), user: User = Depends(require_roles("client", "lawyer"))):
    """Demo discovery using recorded specialization and case counts; no invented wins."""
    rows = db.execute(select(User, LawyerProfile).join(LawyerProfile, LawyerProfile.user_id == User.id).where(User.role == UserRole.lawyer, User.is_active.is_(True))).all()
    result = []
    for lawyer, profile in rows:
        total = db.scalar(select(func.count(Case.id)).where(Case.lawyer_id == lawyer.id)) or 0
        closed = db.scalar(select(func.count(Case.id)).where(Case.lawyer_id == lawyer.id, Case.status.in_([CaseStatus.disposed, CaseStatus.closed]))) or 0
        specialty = profile.specialization or "General practice"
        matches = bool(category and category.lower() in specialty.lower())
        result.append({"id": lawyer.id, "name": lawyer.name, "specialization": specialty, "tracked_cases": total, "concluded_cases": closed, "demo_profile": bool(lawyer.is_demo), "category_match": matches})
    result.sort(key=lambda x: (-int(x["category_match"]), -x["tracked_cases"], x["name"]))
    return result
