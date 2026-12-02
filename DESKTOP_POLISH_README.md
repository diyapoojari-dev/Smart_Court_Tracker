# Smart Court Tracker — Desktop Polish (Viva-safe)

This is a *copy* of the integrated final source with focused Flutter web/desktop usability changes. The login, navigation labels, case registration fields, color palette, and existing backend APIs have not been redesigned. Screens will remain recognizable compared with Appendix B of the submitted report.

## Changes

- Home dashboard initially shows 8 case cards, with a **View all / Show fewer** control to reduce visual clutter. Searching still shows all matches.
- The dashboard displays the tracked-case count and a **Refresh cases** icon with a progress state and connection-error feedback.
- The Search tab shows an informative empty state.
- Windows/Chrome keyboard shortcuts **Ctrl+1** through **Ctrl+6** select Home, Search, Tracked, Glossary, Assistant, Alerts respectively (browser shortcuts may take precedence on some systems).
- The API client applies a 30-second timeout to HTTP calls so a disconnected backend does not leave UI operations waiting indefinitely.
- A case-save loading spinner uses white contrast against the navy button.

## Safety and setup

1. **Keep your currently working SmartCourtTracker folder unchanged as a backup.** Extract this ZIP to a separate folder. Do not overwrite your working installation just before a demo.
2. This ZIP intentionally contains **no `backend/.env`, no `.db` file, and no private credentials**. For local testing, copy the existing `.env` and database from your working backend into the *new* backend directory (only after stopping the running processes). Keep them private. Do not replace your working originals.
3. Activate the new backend's virtual environment and run from the new backend folder:
   `python -m uvicorn app.main:app --host 127.0.0.1 --port 8000`
4. From the new frontend folder: `flutter pub get` and `flutter analyze`, then run:
   `flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1`
   Use your existing public FCM VAPID key if testing web push. Never copy private credentials into the ZIP.
5. Smoke test the laptop demo: lawyer login, cases, search, case registration, hearing updates, calendar, notifications, client login, logout.
6. Only after it passes should you repoint the desktop shortcut/launcher to this new folder.

## Verification done here

- Checked changes against the source and passed Python backend **syntax compilation**.
- **Flutter SDK was not present in the editing environment**, so no `flutter analyze`, Flutter UI test, or live API integration test was performed. Run those commands on your Windows laptop.

## Scope

This is a visual-consistency and usability patch **not** a new APK, standalone Windows executable, redesign, CNR integration, or backend feature release. It does not resolve all previously identified report/source mismatches.
