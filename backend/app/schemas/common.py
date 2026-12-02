from datetime import date, datetime, time
from pydantic import BaseModel, ConfigDict, EmailStr, Field
from app.models.entities import UserRole, CaseStatus, HearingStatus

class ORMModel(BaseModel):
    model_config = ConfigDict(from_attributes=True)

class RegisterRequest(BaseModel):
    name: str = Field(min_length=2, max_length=150)
    email: EmailStr
    password: str = Field(min_length=10, max_length=128)
    phone: str | None = Field(default=None, max_length=30)
    role: UserRole
    specialization: str | None = Field(default=None, max_length=150)
    invitation_code: str | None = Field(default=None, min_length=10, max_length=200)

class LoginRequest(BaseModel):
    email: EmailStr
    password: str
    role: UserRole

class UserOut(ORMModel):
    id: int
    name: str
    email: EmailStr
    phone: str | None
    role: UserRole

class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut

class ClientOut(ORMModel):
    id: int
    name: str
    email: EmailStr
    phone: str | None

class CaseCreate(BaseModel):
    case_number: str = Field(min_length=2, max_length=80)
    title: str = Field(min_length=2, max_length=255)
    category: str = Field(min_length=2, max_length=100)
    filing_date: date
    court_id: int
    client_id: int
    description: str | None = None

class CaseStatusUpdate(BaseModel):
    status: CaseStatus

class CaseOut(ORMModel):
    id: int
    case_number: str
    title: str
    category: str
    status: CaseStatus
    filing_date: date
    court_id: int
    lawyer_id: int
    client_id: int
    description: str | None
    is_demo: bool

class HearingCreate(BaseModel):
    hearing_date: date
    hearing_time: time
    courtroom: str | None = Field(default=None, max_length=100)
    purpose: str = Field(min_length=2, max_length=255)

class HearingUpdate(BaseModel):
    hearing_date: date | None = None
    hearing_time: time | None = None
    courtroom: str | None = None
    purpose: str | None = Field(default=None, min_length=2, max_length=255)
    status: HearingStatus | None = None

class HearingOut(ORMModel):
    id: int
    case_id: int
    hearing_date: date
    hearing_time: time
    courtroom: str | None
    purpose: str
    status: HearingStatus
    update_source: str

class DeviceTokenCreate(BaseModel):
    token: str = Field(min_length=20, max_length=512)
    platform: str = Field(pattern="^(android|windows|ios|web)$")

class NotificationOut(ORMModel):
    id: int
    title: str
    body: str
    delivery_status: str
    created_at: datetime
    read_at: datetime | None
