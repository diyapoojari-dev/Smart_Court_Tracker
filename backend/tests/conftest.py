import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.main import app
from app.models.entities import User, UserRole, LawyerProfile, ClientProfile, Court, Case, CaseStatus
from app.authentication.security import hash_password, create_access_token


@pytest.fixture()
def db_session():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    session = TestingSession()
    try:
        yield session
    finally:
        session.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


@pytest.fixture()
def client(db_session):
    def override_get_db():
        yield db_session
    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.clear()


@pytest.fixture()
def actors(db_session):
    lawyer = User(name="Test Lawyer", email="lawyer@example.com", password_hash=hash_password("TestPassword!123"), role=UserRole.lawyer)
    client_user = User(name="Test Client", email="client@example.com", password_hash=hash_password("TestPassword!123"), role=UserRole.client)
    other_lawyer = User(name="Other Lawyer", email="other@example.com", password_hash=hash_password("TestPassword!123"), role=UserRole.lawyer)
    other_client = User(name="Other Client", email="otherclient@example.com", password_hash=hash_password("TestPassword!123"), role=UserRole.client)
    db_session.add_all([lawyer, client_user, other_lawyer, other_client])
    db_session.flush()
    db_session.add_all([LawyerProfile(user_id=lawyer.id), LawyerProfile(user_id=other_lawyer.id), ClientProfile(user_id=client_user.id), ClientProfile(user_id=other_client.id)])
    court = Court(name="Demo Court", city="Bengaluru", state="Karnataka", country="India", is_demo=True)
    db_session.add(court)
    db_session.flush()
    case = Case(case_number="TEST-001", title="Test case", category="Civil", status=CaseStatus.pending,
                filing_date=__import__("datetime").date(2026, 1, 1), court_id=court.id,
                lawyer_id=lawyer.id, client_id=client_user.id, is_demo=True)
    other_case = Case(case_number="TEST-002", title="Private case", category="Civil", status=CaseStatus.pending,
                      filing_date=__import__("datetime").date(2026, 1, 1), court_id=court.id,
                      lawyer_id=other_lawyer.id, client_id=other_client.id, is_demo=True)
    db_session.add_all([case, other_case])
    db_session.commit()
    return {"lawyer": lawyer, "client": client_user, "other_lawyer": other_lawyer,
            "other_client": other_client, "case": case, "other_case": other_case,
            "lawyer_token": create_access_token(str(lawyer.id)),
            "client_token": create_access_token(str(client_user.id)),
            "other_lawyer_token": create_access_token(str(other_lawyer.id))}
