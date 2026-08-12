# Dart Counter

A simple, fast scorekeeping app for playing darts — built for casual games with friends, no professional darts experience required.

Built with [Flutter](https://flutter.dev), currently targeting Android.

## Features

- **501 and 301** game modes
- **Double-out** finishing (must land the last dart on a double)
- Optional **double-in** ("pub rules" — you must hit a double to open your score before points count)
- Quick-score keypad with one-tap buttons for common turn totals, plus a **built-in calculator** for adding up individual dart values
- Tap any player to jump straight to them, skipping missed turns without extra taps
- Checkout suggestions, shown as a tappable one-tap finish
- Undo the last turn
- Compact, scales automatically to fit any number of players and any screen size
- Keeps the screen awake during a game

## Getting started

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install) and an Android device or emulator.

```bash
flutter pub get
flutter run
```

To build a release APK:

```bash
flutter build apk --release
```

The output APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Running tests

```bash
flutter test
```

## Project structure

- `lib/models/` — pure Dart game rules (scoring, bust/checkout detection, double-in/double-out), no Flutter dependency
- `lib/logic/` — checkout suggestion calculator and the calculator popup's expression evaluator
- `lib/state/` — `Provider`-based state management wrapping the game model
- `lib/screens/` and `lib/widgets/` — the UI

## Author

Developed by **David Chege**.
