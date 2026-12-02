"""Invitation single-use, role guards, directory and case-conclusion regression tests."""
from datetime import date, timedelta, time
from fastapi import HTTPException
from app.models.entities import ClientInvitation, Case, CaseStatus, Hearing, HearingStatus, Notification
from sqlalchemy import select


def auth(token):
    return {'Authorization': f'Bearer {token}'}


def test_invitation_redeem_and_discovery(client, actors, db_session):
    lawyer_headers = auth(actors['lawyer_token'])
    client_headers = auth(actors['client_token'])
    assert client.post('/api/v1/clients/invitations', json={'email': 'newclient@example.com'}, headers=client_headers).status_code == 403
    response = client.post('/api/v1/clients/invitations', json={'email': 'newclient@example.com'}, headers=lawyer_headers)
    assert response.status_code == 201, response.text
    code = response.json()['invitation_code']
    assert len(code) > 20
    assert code not in db_session.scalar(select(ClientInvitation)).code_hash
    registered = client.post('/api/v1/auth/register', json={
        'name': 'New Client', 'email': 'newclient@example.com',
        'password': 'NewPassword!2026', 'role': 'client', 'invitation_code': code,
    })
    assert registered.status_code == 201, registered.text
    replay = client.post('/api/v1/auth/register', json={
        'name': 'Different Client', 'email': 'different@example.com',
        'password': 'NewPassword!2026', 'role': 'client', 'invitation_code': code,
    })
    assert replay.status_code == 400
    directory = client.get('/api/v1/clients/lawyers/discover?category=Civil', headers=client_headers)
    assert directory.status_code == 200, directory.text
    assert directory.json()[0]['tracked_cases'] >= 1
    assert all('win_rate' not in item for item in directory.json())


def test_disposed_case_cancels_hearings(client, actors, db_session, monkeypatch):
    import app.routes.cases as cases_route
    monkeypatch.setattr(cases_route, 'sync_hearing_for_user', lambda *args, **kwargs: 'not_connected')
    case = actors['case']
    hearing = Hearing(case_id=case.id, hearing_date=date.today() + timedelta(days=3),
                      hearing_time=time(10, 30), purpose='Evidence', status=HearingStatus.scheduled)
    db_session.add(hearing)
    db_session.flush()
    reminder = Notification(recipient_user_id=actors['lawyer'].id, case_id=case.id,
                            hearing_id=hearing.id, title='Upcoming', body='Old date',
                            event_key=f'hearing:{hearing.id}:reminder:tomorrow:test:user:{actors["lawyer"].id}',
                            delivery_status='pending')
    db_session.add(reminder)
    db_session.commit()
    response = client.patch(f'/api/v1/cases/{case.id}/status',
        json={'status': 'disposed'}, headers=auth(actors['lawyer_token']))
    assert response.status_code == 200, response.text
    db_session.refresh(hearing)
    db_session.refresh(reminder)
    assert hearing.status == HearingStatus.cancelled
    assert reminder.delivery_status == 'superseded'
    assert db_session.get(Case,case.id).status == CaseStatus.disposed
