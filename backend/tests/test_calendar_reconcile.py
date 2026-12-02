"""Offline periodic calendar reconciliation tests."""
from datetime import date, time
from sqlalchemy import select
from app.integrations import reconcile
from app.models.entities import CalendarConnection, CalendarEvent, Hearing, HearingStatus


def test_reconcile_only_linked_users_and_upcoming_hearings(db_session, actors, monkeypatch):
    lawyer, client = actors["lawyer"], actors["client"]
    outsider = actors["other_lawyer"]
    db_session.add_all([
        CalendarConnection(user_id=lawyer.id, provider="google", is_enabled=True, encrypted_refresh_token="encrypted"),
        CalendarConnection(user_id=client.id, provider="google", is_enabled=True, encrypted_refresh_token="encrypted"),
        CalendarConnection(user_id=outsider.id, provider="google", is_enabled=False, encrypted_refresh_token="encrypted"),
    ])
    hearing = Hearing(case_id=actors["case"].id, hearing_date=date(2026, 12, 15), hearing_time=time(10), purpose="Evidence", status=HearingStatus.scheduled)
    db_session.add(hearing)
    db_session.commit()
    called = []
    def fake_sync(db, user, hearing, case):
        called.append((user.id, hearing.id, case.id))
        return "synced"
    monkeypatch.setattr(reconcile, "sync_hearing_for_user", fake_sync)
    result = reconcile.reconcile_calendars(db_session, today=date(2026, 11, 20))
    assert result == {"connections": 2, "synced": 2, "removed": 0, "failed": 0}
    assert {row[0] for row in called} == {lawyer.id, client.id}


def test_reconcile_recovers_after_failure_and_includes_old_mapped_hearings(db_session, actors, monkeypatch):
    lawyer = actors["lawyer"]
    db_session.add(CalendarConnection(user_id=lawyer.id, provider="google", is_enabled=True, encrypted_refresh_token="encrypted"))
    old = Hearing(case_id=actors["case"].id, hearing_date=date(2026, 1, 1), hearing_time=time(10), purpose="Old", status=HearingStatus.cancelled)
    later = Hearing(case_id=actors["case"].id, hearing_date=date(2026, 12, 15), hearing_time=time(10), purpose="New", status=HearingStatus.scheduled)
    db_session.add_all([old, later]); db_session.flush()
    db_session.add(CalendarEvent(user_id=lawyer.id, hearing_id=old.id, provider_event_id="old-event", sync_status="synced"))
    db_session.commit()
    def fake_sync(db, user, hearing, case):
        if hearing.id == old.id:
            raise RuntimeError("Mock Google API unavailable")
        return "synced"
    monkeypatch.setattr(reconcile, "sync_hearing_for_user", fake_sync)
    result = reconcile.reconcile_calendars(db_session, today=date(2026, 11, 20))
    assert result["failed"] == 1
    assert result["synced"] == 1
