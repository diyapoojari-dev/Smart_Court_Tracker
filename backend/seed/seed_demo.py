"""Create clearly labelled, synthetic demo data (4 lawyers, 12 clients, 100 cases)."""
from datetime import date, time, timedelta
from sqlalchemy import select
from app.database import Base, SessionLocal, engine
from app.models.entities import User, UserRole, LawyerProfile, ClientProfile, Court, Case, CaseStatus, Hearing, HearingStatus, CaseTimeline
from app.authentication.security import hash_password

CATEGORIES = ["Civil", "Criminal", "Family", "Consumer", "Property", "Employment", "Commercial"]
COURT_NAMES = ["Bengaluru City Civil Court", "Family Court Bengaluru", "District Consumer Commission", "Small Causes Court", "Magistrate Court Bengaluru"]
STATUSES = [CaseStatus.active, CaseStatus.pending, CaseStatus.postponed, CaseStatus.disposed]


def main():
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        if db.scalar(select(Case.id).where(Case.is_demo.is_(True)).limit(1)):
            print("Demo records already exist; seed skipped. Delete the demo database or demo rows to reseed.")
            return
        lawyers, clients = [], []
        for i in range(1, 5):
            email = f"lawyer{i}@smartcourt.demo"
            user = db.scalar(select(User).where(User.email == email))
            if not user:
                user = User(name=f"Advocate Demo {i}", email=email, phone=f"90000000{i:02d}", password_hash=hash_password("DemoPass!2026"), role=UserRole.lawyer, is_demo=True)
                db.add(user); db.flush(); db.add(LawyerProfile(user_id=user.id, specialization=CATEGORIES[(i-1) % len(CATEGORIES)]))
            lawyers.append(user)
        for i in range(1, 13):
            email = f"client{i}@smartcourt.demo"
            user = db.scalar(select(User).where(User.email == email))
            if not user:
                user = User(name=f"Client Demo {i}", email=email, phone=f"91100000{i:02d}", password_hash=hash_password("DemoPass!2026"), role=UserRole.client, is_demo=True)
                db.add(user); db.flush(); db.add(ClientProfile(user_id=user.id))
            clients.append(user)
        courts = []
        for name in COURT_NAMES:
            court = db.scalar(select(Court).where(Court.name == name))
            if not court:
                court = Court(name=name, city="Bengaluru", state="Karnataka", country="India", is_demo=True)
                db.add(court); db.flush()
            courts.append(court)
        db.flush()
        base = date.today()
        for i in range(1, 101):
            lawyer = lawyers[(i-1) % len(lawyers)]
            client = clients[(i-1) % len(clients)]
            status = STATUSES[(i-1) % len(STATUSES)]
            filing = base - timedelta(days=45 + i * 11)
            case = Case(case_number=f"DEMO-{2024 + (i % 3)}/{i:03d}", title=f"Demo Party {i} v. Demo Respondent {i}", category=CATEGORIES[(i-1) % len(CATEGORIES)], status=status, filing_date=filing, court_id=courts[(i-1) % len(courts)].id, lawyer_id=lawyer.id, client_id=client.id, description="Synthetic demonstration record. Not an official court record.", is_demo=True)
            db.add(case); db.flush()
            db.add(CaseTimeline(case_id=case.id, event_type="case_created", message="Synthetic demonstration case created", source="demo_seed"))
            hearing_date = base + timedelta(days=(i % 45) + 1)
            hearing_status = HearingStatus.postponed if status == CaseStatus.postponed else (HearingStatus.completed if status == CaseStatus.disposed else HearingStatus.scheduled)
            db.add(Hearing(case_id=case.id, hearing_date=hearing_date, hearing_time=time(hour=10 + (i % 6), minute=30), courtroom=f"Hall {(i % 8) + 1}", purpose=["Initial hearing", "Evidence", "Arguments", "Case management"][i % 4], status=hearing_status, update_source="demo_seed"))
        db.commit()
        print("Seeded 4 lawyer accounts, 12 client accounts, 5 courts and 100 synthetic cases with hearings.")
        print("Demo login password for all seeded accounts: DemoPass!2026")
    except Exception:
        db.rollback(); raise
    finally:
        db.close()

if __name__ == "__main__":
    main()
