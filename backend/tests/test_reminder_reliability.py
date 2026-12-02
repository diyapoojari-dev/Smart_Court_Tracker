"""Regression coverage for duplicate, stale and inappropriate reminders."""
from datetime import datetime, date, time, timedelta
from zoneinfo import ZoneInfo
from sqlalchemy import select
from app.models.entities import Hearing, HearingStatus, Notification
from app.notifications import scheduling

TZ = ZoneInfo("Asia/Kolkata")


def test_reminders_are_idempotent_and_visible_to_both_parties(db_session, actors, monkeypatch):
    now = datetime(2026, 11, 19, 9, 0, tzinfo=TZ)
    hearing = Hearing(case_id=actors["case"].id, hearing_date=date(2026, 11, 20),
                      hearing_time=time(10, 30), purpose="Arguments", status=HearingStatus.scheduled)
    db_session.add(hearing)
    db_session.commit()
    hearing_id = hearing.id
    lawyer_id, client_id = actors["lawyer"].id, actors["client"].id
    monkeypatch.setattr(scheduling, "SessionLocal", lambda: db_session)
    assert scheduling.create_due_reminder_rows(now) == 2
    assert scheduling.create_due_reminder_rows(now) == 0
    rows = db_session.scalars(select(Notification).where(Notification.hearing_id == hearing_id)).all()
    assert len(rows) == 2
    assert {row.recipient_user_id for row in rows} == {lawyer_id, client_id}


def test_reminders_not_created_for_cancelled_or_finished_hearings(db_session, actors, monkeypatch):
    now = datetime(2026, 11, 19, 12, 0, tzinfo=TZ)
    db_session.add_all([
        Hearing(case_id=actors["case"].id, hearing_date=now.date(), hearing_time=time(9, 0), purpose="Past", status=HearingStatus.scheduled),
        Hearing(case_id=actors["case"].id, hearing_date=now.date() + timedelta(days=1), hearing_time=time(9, 0), purpose="Cancelled", status=HearingStatus.cancelled),
        Hearing(case_id=actors["case"].id, hearing_date=now.date() + timedelta(days=1), hearing_time=time(10, 0), purpose="Postponed", status=HearingStatus.postponed),
    ])
    db_session.commit()
    monkeypatch.setattr(scheduling, "SessionLocal", lambda: db_session)
    assert scheduling.create_due_reminder_rows(now) == 0


def test_reschedule_supersedes_undelivered_old_reminders(client, db_session, actors, monkeypatch):
    import app.routes.hearings as hearing_routes
    monkeypatch.setattr(hearing_routes, "sync_hearing_for_user", lambda *args, **kwargs: "not_connected")
    hearing = Hearing(case_id=actors["case"].id, hearing_date=date(2026, 11, 20),
                      hearing_time=time(10, 0), purpose="Arguments", status=HearingStatus.scheduled)
    db_session.add(hearing)
    db_session.flush()
    recipients = (actors["lawyer"].id, actors["client"].id)
    for i, recipient in enumerate(recipients):
        db_session.add(Notification(recipient_user_id=recipient, case_id=actors["case"].id,
                                    hearing_id=hearing.id, title="Tomorrow", body="Old date",
                                    event_key=f"hearing:{hearing.id}:reminder:tomorrow:2026-11-19:user:{recipient}",
                                    delivery_status="pending" if i == 0 else "stored"))
    db_session.commit()
    response = client.patch(f"/api/v1/hearings/{hearing.id}",
                            headers={"Authorization": f"Bearer {actors['lawyer_token']}"},
                            json={"hearing_date": "2026-12-01"})
    assert response.status_code == 200
    reminders = db_session.scalars(select(Notification).where(
        Notification.hearing_id == hearing.id, Notification.event_key.like("%:reminder:%"))).all()
    assert len(reminders) == 2
    assert all(item.delivery_status == "superseded" for item in reminders)
    updates = db_session.scalars(select(Notification).where(
        Notification.hearing_id == hearing.id, Notification.title == "Hearing updated")).all()
    assert {item.recipient_user_id for item in updates} == set(recipients)


def test_superseded_reminder_is_hidden_from_inbox(client, db_session, actors):
    db_session.add_all([
        Notification(recipient_user_id=actors["lawyer"].id, title="Old reminder", body="Old date",
                     event_key="obsolete-reminder", delivery_status="superseded"),
        Notification(recipient_user_id=actors["lawyer"].id, title="Current update", body="New date",
                     event_key="current-update", delivery_status="stored"),
    ])
    db_session.commit()
    response = client.get("/api/v1/notifications", headers={
        "Authorization": f"Bearer {actors['lawyer_token']}"})
    assert response.status_code == 200
    assert [item["title"] for item in response.json()] == ["Current update"]
