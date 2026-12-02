# Phase 3 — Flutter API connection

## Implemented in this phase
- Added a shared Dart HTTP API client (`frontend/lib/api_service.dart`).
- Login and registration now call FastAPI instead of checking/creating local in-memory accounts.
- The UI maps the selected `user` mode to backend `client` role.
- After authentication, the app fetches the signed-in user's cases and hearings from the backend. The backend enforces which cases that account can see.
- Updated the demo login panel to use the seeded backend accounts.
- Removed the Flutter foreground-only minute timer; reminder generation belongs to the backend worker.
- Added Android emulator / Windows API base URL instructions.

## Not yet implemented
- Flutter create-case form writing to `POST /cases`.
- Hearing reschedule/cancel forms writing to `PATCH /hearings/{id}`.
- Timeline, notification inbox and mark-read API binding.
- Secure persistent JWT storage (token is currently memory-only).
- FCM token registration and Windows background notification delivery.
- Google Calendar OAuth and sync.

## Validation
- Python backend source compiles.
- Flutter SDK is not installed in this execution environment, so `flutter pub get`, analyzer, Android build and Windows build could not be run here.
