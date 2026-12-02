from datetime import date, time, timedelta, datetime, timezone
import jwt
from app.config import settings
from app.models.entities import Hearing, Notification


def auth(token):
    return {"Authorization": f"Bearer {token}"}


def test_health_endpoint_is_available(client):
    response = client.get("/health")
    assert response.status_code == 200


def test_login_returns_token_and_rejects_wrong_role(client, actors):
    response = client.post("/api/v1/auth/login", json={
        "email": "lawyer@example.com", "password": "TestPassword!123", "role": "lawyer"
    })
    assert response.status_code == 200
    assert response.json()["access_token"]
    wrong_role = client.post("/api/v1/auth/login", json={
        "email": "lawyer@example.com", "password": "TestPassword!123", "role": "client"
    })
    assert wrong_role.status_code == 401


def test_expired_token_is_rejected(client, actors):
    expired = jwt.encode({"sub": str(actors["lawyer"].id),
                          "exp": datetime.now(timezone.utc) - timedelta(minutes=1)},
                         settings.secret_key, algorithm="HS256")
    response = client.get("/api/v1/cases", headers=auth(expired))
    assert response.status_code == 401


def test_lawyer_and_client_only_see_assigned_cases(client, actors):
    lawyer_cases = client.get("/api/v1/cases", headers=auth(actors["lawyer_token"])).json()
    client_cases = client.get("/api/v1/cases", headers=auth(actors["client_token"])).json()
    assert [case["case_number"] for case in lawyer_cases] == ["TEST-001"]
    assert [case["case_number"] for case in client_cases] == ["TEST-001"]
    hidden = client.get(f"/api/v1/cases/{actors['other_case'].id}", headers=auth(actors["client_token"]))
    assert hidden.status_code == 404


def test_client_cannot_change_hearing(client, actors, db_session):
    hearing = Hearing(case_id=actors["case"].id, hearing_date=date(2026, 12, 1),
                      hearing_time=time(10, 0), purpose="Arguments")
    db_session.add(hearing)
    db_session.commit()
    response = client.patch(f"/api/v1/hearings/{hearing.id}", headers=auth(actors["client_token"]),
                            json={"status": "cancelled"})
    assert response.status_code == 403


def test_hearing_change_creates_notifications_for_both_parties(client, actors, db_session, monkeypatch):
    import app.routes.hearings as hearings_route
    monkeypatch.setattr(hearings_route, "sync_hearing_for_user", lambda *args, **kwargs: "not_connected")
    hearing = Hearing(case_id=actors["case"].id, hearing_date=date(2026, 12, 1),
                      hearing_time=time(10, 0), purpose="Arguments")
    db_session.add(hearing)
    db_session.commit()
    response = client.patch(f"/api/v1/hearings/{hearing.id}", headers=auth(actors["lawyer_token"]),
                            json={"hearing_date": "2026-12-08", "status": "postponed"})
    assert response.status_code == 200
    assert response.json()["hearing_date"] == "2026-12-08"
    rows = db_session.query(Notification).filter(Notification.hearing_id == hearing.id).all()
    assert {row.recipient_user_id for row in rows} == {actors["lawyer"].id, actors["client"].id}


def test_lawyer_cannot_edit_another_lawyers_hearing(client, actors, db_session):
    hearing = Hearing(case_id=actors["other_case"].id, hearing_date=date(2026, 12, 1),
                      hearing_time=time(10, 0), purpose="Arguments")
    db_session.add(hearing)
    db_session.commit()
    response = client.patch(f"/api/v1/hearings/{hearing.id}", headers=auth(actors["lawyer_token"]),
                            json={"hearing_date": "2026-12-10"})
    assert response.status_code == 404


def test_admin_registration_is_blocked(client):
    response = client.post("/api/v1/auth/register", json={
        "name": "Admin Attempt", "email": "admin@example.com",
        "password": "StrongPassword!123", "role": "admin"
    })
    assert response.status_code == 403


def test_lawyer_can_create_hearing_and_both_parties_are_notified(client, actors, db_session, monkeypatch):
    import app.routes.hearings as hearings_route
    monkeypatch.setattr(hearings_route, "sync_hearing_for_user", lambda *args, **kwargs: "not_connected")
    response = client.post(f"/api/v1/hearings/case/{actors['case'].id}",
                           headers=auth(actors["lawyer_token"]),
                           json={"hearing_date": "2026-12-15", "hearing_time": "11:30:00", "purpose": "Final arguments"})
    assert response.status_code == 201
    rows = db_session.query(Notification).filter(Notification.hearing_id == response.json()["id"]).all()
    assert len(rows) == 2
