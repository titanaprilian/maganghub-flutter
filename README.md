# auto_attendance

Flutter Android application for scheduled background attendance checks with no custom backend server.

## Prerequisites

Install the tools below before running commands in this repository:

- Flutter 3.50.x and Dart 3.14.x
- Android SDK with `ANDROID_HOME` configured and `adb` on `PATH`
- Very Good CLI (`dart pub global activate very_good_cli`)
- Patrol CLI (`dart pub global activate patrol_cli`)

## Setup

Install dependencies and generate localization files:

```bash
flutter pub get
flutter gen-l10n
```

## Run the app

Launch a flavor with its matching entry point. The `development` flavor uses fake data sources only.

```bash
# Development
flutter run --flavor development --target lib/main_development.dart

# Staging
flutter run --flavor staging --target lib/main_staging.dart

# Production
flutter run --flavor production --target lib/main_production.dart
```

Build the development APK:

```bash
flutter build apk --flavor development --target lib/main_development.dart
```

## Run checks and tests

Run formatting, static analysis, duplicate code detection, and unit and widget tests with coverage:

```bash
dart format --set-exit-if-changed .
flutter analyze
npx --yes jscpd@5
very_good test --coverage
```

Run the Android Patrol smoke test on a running emulator or connected device:

```bash
patrol test --flavor development --target patrol_test/app_smoke_test.dart
```

## Continuous integration

The GitHub Actions workflow in `.github/workflows/main.yaml` uses `VeryGoodOpenSource/very_good_workflows` (`flutter_package.yml@v1`) to run format checks, `flutter analyze`, `bloc lint`, and `very_good test --coverage` on pushes and pull requests to `main`.
