# Smart Court Tracker — updated prototype

Smart Court Tracker is a Flutter prototype for tracking sample cases, hearing dates, reminders, and general legal information.

## What changed

- **Role-first onboarding:** choose Client or Lawyer before reaching the account screen.
- **Sign in / create account:** separate tabs for existing and new users, with a more polished responsive layout.
- **Expanded sample data:** more demo cases and hearing records are included for the client and lawyer accounts.
- **Hearing reminder workflow:** the app checks upcoming hearing dates while the app is open and creates in-app reminders for hearings today or tomorrow. Adding a case can also add a reminder note.
- **Hearing postponement simulator:** open **Alerts**, then use **Simulate court postponement** on a sample hearing. The demo moves the date forward by seven days, updates the case record, and adds a notification visible to the linked client/lawyer account.
- **Court guide chatbot:** gives general legal-term explanations, case-preparation checklists, filing-preparation guidance, hearing information from the current demo data, and escalation guidance for high-stakes questions. It clearly states that it is not a lawyer.
- **UI refinements:** updated sign-in, role selection, chat layout, and an Alerts & Reminders screen.

## Run the app

1. Install Flutter and ensure `flutter doctor` is successful.
2. Open a terminal in the `frontend` folder.
3. Run:

   ```bash
   flutter pub get
   flutter run
   ```

## Demo accounts

- Client: `user@demo.com` / `user123`
- Client: `priya@demo.com` / `priya123`
- Lawyer: `lawyer@demo.com` / `lawyer123`
- Lawyer: `advocate@demo.com` / `advocate123`

Newly created accounts currently live in memory and are cleared when the app restarts. Demo case changes also live in memory.

## Important prototype limitations

This project currently uses **local in-memory sample data**. It is not connected to a court's official case-status API, eCourts, email/SMS delivery, or a push-notification service. The periodic reminder check runs only while the app is open; it is not an operating-system background notification. The postponement action is a simulator for demonstrating the workflow, not a real court update.

To make the system production-ready, the next steps are:
1. Integrate a verified and authorised official court data source; never infer or fabricate hearing dates.
2. Add a secure backend and persistent database with user authentication, access control, audit logs, and encrypted storage.
3. Add scheduled server jobs and a push-notification provider (plus user consent and notification permissions) so reminders work when the app is closed.
4. Connect an actual language model through a secure backend if AI-generated conversations are required. Never put API keys in the Flutter client. Add privacy protections, legal-domain evaluation, and escalation rules.
5. Validate all legal guidance with qualified legal professionals before deployment.

## Legal information disclaimer

The chatbot is for general information and preparation only. It is not a lawyer, does not create an advocate-client relationship, and must not be treated as legal advice. Users should consult a qualified advocate or relevant legal-aid service for case-specific questions, court deadlines, legal strategy, or urgent matters. Do not enter sensitive personal information into this demo.


## FastAPI connection (Phase 3)

The login/register flow and case/hearing loading now use the FastAPI backend. Start the backend first and seed its demo data as described in `../backend/README.md`.

Windows desktop:

```powershell
flutter pub get
flutter run -d windows --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

Android emulator:

```powershell
flutter run -d <android-device-id> --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

For a physical Android phone, replace `10.0.2.2` with the LAN IP address of the computer running FastAPI and ensure both devices are on a reachable network. Configure Android cleartext/network policy or HTTPS appropriately before production; do not expose a development API publicly.

The app currently keeps the JWT in memory for the active app session. Secure persistent token storage, create-case/hearing forms wired to write APIs, notification inbox API binding, Firebase token registration, Windows push and Google Calendar sync remain subsequent integration tasks.

## Phase 5: calendar and notifications setup

- Run `flutter pub get` after the dependency changes.
- Android: add your Firebase project's `google-services.json` to `android/app/`. Configure iOS separately with `GoogleService-Info.plist`. Without native Firebase configuration, the app still opens but remote push token registration is skipped.
- Google Calendar: configure OAuth credentials and callback URL in the backend `.env` as described in `../backend/README.md`. The callback is a backend web URL; after Google shows the success response, return to the app and tap **Sync hearings**.
- Windows: local notifications can display while the Windows app is running; server-initiated Windows push is not included in this phase.
- Android emulator API URL: `--dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1`.
