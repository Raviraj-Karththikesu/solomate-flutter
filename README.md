# solomate_flutter

SoloMate - Solo Travel Mobile Application

## Run it locally (team)

The app needs the local backend. Clone `solomate-backend` next to this repo (same parent folder,
both on `develop`; clone `solomate-angular` there too), then double-click
`solomate-backend\local-dev\START-SOLOMATE.cmd`. The first time, it sets up your local database. Then it
starts the backend, the admin web and this app (http://localhost:8080). Demo accounts are ready
(password `Demo@12345`). Android phone and troubleshooting: `solomate-backend/local-dev/README.md`.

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
