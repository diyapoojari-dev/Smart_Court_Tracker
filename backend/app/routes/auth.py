from fastapi import APIRouter, Depends, HTTPException, status
from datetime import datetime, timezone
from hashlib import sha256
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.database import get_db
from app.models.entities import User, LawyerProfile, ClientProfile, ClientInvitation
from app.schemas.common import RegisterRequest, LoginRequest, TokenOut, UserOut
from app.authentication.security import hash_password, verify_password, create_access_token

router = APIRouter(prefix="/auth", tags=["Authentication"])

@router.post("/register", response_model=TokenOut, status_code=201)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    if payload.role.value == "admin":
        raise HTTPException(status_code=403, detail="Administrator accounts cannot be self-registered")
    if db.scalar(select(User).where(User.email == payload.email.lower())):
        raise HTTPException(status_code=409, detail="An account with this email already exists")
    invitation = None
    if payload.invitation_code:
        if payload.role.value != "client":
            raise HTTPException(status_code=400, detail="Invitations are for client accounts")
        code_hash = sha256(payload.invitation_code.strip().encode()).hexdigest()
        invitation = db.scalar(select(ClientInvitation).where(ClientInvitation.code_hash == code_hash))
        if not invitation or invitation.accepted_at is not None or invitation.expires_at.replace(tzinfo=timezone.utc) < datetime.now(timezone.utc) or invitation.email != payload.email.lower():
            raise HTTPException(status_code=400, detail="Invalid, expired, or mismatched invitation")
    user = User(name=payload.name.strip(), email=payload.email.lower(), phone=payload.phone,
                password_hash=hash_password(payload.password), role=payload.role)
    db.add(user)
    db.flush()
    if payload.role.value == "lawyer":
        db.add(LawyerProfile(user_id=user.id, specialization=payload.specialization))
    else:
        db.add(ClientProfile(user_id=user.id))
    if invitation is not None:
        invitation.accepted_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(user)
    return TokenOut(access_token=create_access_token(str(user.id)), user=UserOut.model_validate(user))

@router.post("/login", response_model=TokenOut)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    user = db.scalar(select(User).where(User.email == payload.email.lower()))
    if not user or not verify_password(payload.password, user.password_hash) or user.role != payload.role or not user.is_active:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Email, password or account type is incorrect")
    return TokenOut(access_token=create_access_token(str(user.id)), user=UserOut.model_validate(user))
