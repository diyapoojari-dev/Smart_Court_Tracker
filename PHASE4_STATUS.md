# Phase 4 – Case, hearing and notification workflows

## Implemented
- Lawyer-only case creation now posts to FastAPI and stores the case in the backend database.
- Case creation accepts the numeric client account ID and court ID used by the backend. The API validates both records and enforces lawyer role.
- Optional first hearing is created through the hearing API after case creation.
- Case records and hearings loaded into Flutter now retain backend IDs.
- Lawyer case details now support rescheduling the next hearing and marking a case disposed through the API.
- Case timeline endpoint added with the same lawyer/client case-visibility rules; case details read timeline events from the backend.
- Notifications screen fetches persistent server notifications and supports marking them as read.
- Existing client case access remains read-only; clients cannot use the lawyer case-creation workflow.

## Verification
- Python backend compile check passed.
- FastAPI smoke tests passed for login, case list, timeline, hearing list, case creation, hearing creation, client notification receipt and mark-as-read.
- A test case named `PHASE4-CHECK-001` was created in the local development SQLite database during verification. The archive excludes local database files; use a clean seed database for the final demo.
- Flutter SDK is not installed in this environment, so `flutter pub get`, `dart format`, analyzer and Android/Windows builds could not be run. Run `flutter pub get` and `flutter analyze` locally before demoing.

## Still pending
- Replace numeric client/court ID fields with a searchable client/court picker.
- Add full hearing edit/cancel/completed controls (current UI covers rescheduling; backend supports the update endpoint).
- Google Calendar OAuth and two-way synchronization.
- Firebase device registration and real Android push delivery; Windows native push delivery.
- Secure persistent token storage and database migrations/automated test suite.
- Production court data integration. Seed data is synthetic and must not be represented as official court records.
