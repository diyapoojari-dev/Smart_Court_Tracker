from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import or_, select
from sqlalchemy.orm import Session
from app.database import get_db
from app.dependencies import get_current_user, require_roles
from app.models.entities import Case, Court, User, UserRole

router = APIRouter(tags=["Reference data"])

@router.get("/courts")
def list_courts(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return [{"id": c.id, "name": c.name, "city": c.city, "state": c.state, "country": c.country} for c in db.scalars(select(Court).order_by(Court.name)).all()]

@router.get("/clients/search")
def search_clients(q: str = Query(min_length=3, max_length=120), db: Session = Depends(get_db), lawyer: User = Depends(require_roles("lawyer"))):
    """Exact email or name/email prefix search; avoids exposing a full client directory."""
    term = q.strip()
    stmt = select(User).where(User.role == UserRole.client, User.is_active.is_(True))
    if "@" in term:
        stmt = stmt.where(User.email == term.lower())
    else:
        stmt = stmt.where(or_(User.name.ilike(f"{term}%"), User.email.ilike(f"{term}%")))
    rows = db.scalars(stmt.order_by(User.name).limit(15)).all()
    return [{"id": u.id, "name": u.name, "email": u.email, "phone": u.phone} for u in rows]
