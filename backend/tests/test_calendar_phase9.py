"""Offline tests for Google Calendar event lifecycle, no Google account needed."""
from datetime import date, time
import sys
import types
from sqlalchemy import select
from app.config import settings
from app.models.entities import CalendarConnection, CalendarEvent, Hearing, HearingStatus
from app.integrations import google_calendar as gc

class FakeEvents:
    def __init__(self):
        self.actions = []
    def insert(self, **kwargs):
        self.actions.append(("insert", kwargs))
        return self
    def update(self, **kwargs):
        self.actions.append(("update", kwargs))
        return self
    def delete(self, **kwargs):
        self.actions.append(("delete", kwargs))
        return self
    def execute(self):
        return {"id": "google-event-123"}


def setup_google(monkeypatch):
    events = FakeEvents()
    service = types.SimpleNamespace(events=lambda: events)
    discovery = types.ModuleType("googleapiclient.discovery")
    discovery.build = lambda *args, **kwargs: service
    errors = types.ModuleType("googleapiclient.errors")
    class HttpError(Exception):
        pass
    errors.HttpError = HttpError
    monkeypatch.setitem(sys.modules, "googleapiclient.discovery", discovery)
    monkeypatch.setitem(sys.modules, "googleapiclient.errors", errors)
    monkeypatch.setattr(gc, "credentials_for", lambda connection: object())
    monkeypatch.setattr(settings, "google_client_id", "test-client")
    monkeypatch.setattr(settings, "google_client_secret", "test-secret")
    return events


def setup_case(db_session, actors):
    user = actors["lawyer"]
    db_session.add(CalendarConnection(user_id=user.id, provider="google", calendar_id="primary",
                                      encrypted_refresh_token="encrypted", is_enabled=True))
    hearing = Hearing(case_id=actors["case"].id, hearing_date=date(2026, 12, 15),
                      hearing_time=time(11, 30), purpose="Evidence", status=HearingStatus.scheduled)
    db_session.add(hearing)
    db_session.commit()
    return user, hearing


def test_google_event_insert_update_delete_and_restore(db_session, actors, monkeypatch):
    events = setup_google(monkeypatch)
    user, hearing = setup_case(db_session, actors)
    case = actors["case"]
    assert gc.sync_hearing_for_user(db_session, user, hearing, case) == "synced"
    db_session.flush()
    mapping = db_session.scalar(select(CalendarEvent).where(CalendarEvent.hearing_id == hearing.id))
    assert mapping.provider_event_id == "google-event-123"
    hearing.hearing_date = date(2026, 12, 20)
    assert gc.sync_hearing_for_user(db_session, user, hearing, case) == "synced"
    assert events.actions[1][1]["body"]["start"]["dateTime"].startswith("2026-12-20")
    hearing.status = HearingStatus.cancelled
    assert gc.sync_hearing_for_user(db_session, user, hearing, case) == "deleted"
    assert mapping.sync_status == "deleted"
    assert gc.sync_hearing_for_user(db_session, user, hearing, case) == "no_event"
    hearing.status = HearingStatus.scheduled
    assert gc.sync_hearing_for_user(db_session, user, hearing, case) == "synced"
    assert [action[0] for action in events.actions] == ["insert", "update", "delete", "insert"]


def test_postponed_without_previous_google_event_does_nothing(db_session, actors, monkeypatch):
    events = setup_google(monkeypatch)
    user, hearing = setup_case(db_session, actors)
    hearing.status = HearingStatus.postponed
    assert gc.sync_hearing_for_user(db_session, user, hearing, actors["case"]) == "no_event"
    assert events.actions == []


def test_readiness_requires_admin(client, actors):
    response = client.get("/api/v1/integrations/readiness", headers={
        "Authorization": f"Bearer {actors['lawyer_token']}"})
    assert response.status_code == 403
