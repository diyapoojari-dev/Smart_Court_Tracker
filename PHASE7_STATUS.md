# Phase 7 — Flutter stability and interface improvements

## Included
- Web-safe notification initialization: native plugins and `dart:io` Platform checks are skipped on Flutter web.
- Updated Flutter local-notifications initialize call for the pinned dependency API.
- Responsive login role header using Wrap, avoiding narrow-width row overflow.
- Selectable demo credentials.
- Case registration shows loading/error/empty states for client search, clears stale selection when search changes, and reports missing court reference data.
- Windows CMake compile definition for existing local-notifications plugin compatibility with recent MSVC.

## Deferred by agreement
- Lawyer discovery, profiles, ranking, and client invite/registration flows are not implemented here.

## Known configuration needs
- In development, FastAPI accepts localhost Flutter web origins on ephemeral ports; production restricts origins to the configured allowlist.
- Firebase/Google Calendar require their service configuration.
- On systems where Windows Smart App Control blocks the unsigned debug executable, use an authorized development environment; do not disable security protections.

## Validation limitations
- Flutter/Dart SDK are unavailable in this build environment, so no Flutter analysis, Chrome runtime test, Android build, or Windows runtime test is claimed.
- Source was statically inspected and packaged. Run `flutter analyze` and `flutter run -d chrome` in a configured development environment.
