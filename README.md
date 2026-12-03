# solomate_flutter

SoloMate - Solo Travel Mobile Application

## Run it locally (team)

The app needs the local backend. Clone `solomate-backend` next to this repo (same parent folder,
both on `develop`) and follow its `local-dev/README.md`: one setup script, then
`local-dev\start-backend.ps1` and `local-dev\start-flutter-web.ps1` (http://localhost:8080) or
`local-dev\start-flutter-android.ps1` for a phone. Demo accounts are ready (password `Demo@12345`).

Running `flutter run` by hand? Always pass `--dart-define=SOLOMATE_API_ORIGIN=https://localhost:7120`,
otherwise the app shows "No internet connection".

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
