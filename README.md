# Dart Counter

A simple, fast scorekeeping app for playing darts — built for casual games with friends, no professional darts experience required.

Built with [Flutter](https://flutter.dev), currently targeting Android.

## Features

- **501 and 301** game modes
- **Double-out** finishing (must land the last dart on a double)
- Optional **double-in** ("pub rules" — you must hit a double to open your score before points count)
- Quick-score keypad with one-tap buttons for common turn totals, plus a **built-in calculator** for adding up individual dart values
- **Voice scoring**: tap the microphone and say "one forty", "40 plus 12", "triple 20 plus 5", "miss", "bust" or "undo" (in English). Uses the phone's own speech recognizer, or an offline one you can switch to while it listens
- Tap any player to jump straight to them, skipping missed turns without extra taps
- Checkout suggestions, shown as a tappable one-tap finish
- Undo the last turn
- **Records**: a win table for everyone who has played, plus every past game with per-player stats
- Remembers player names, and offers a rematch with the first throw passed on
- Light and dark mode, following the phone's setting
- **Shared family history** — games are backed up to the cloud and shared between the family's phones, and still work offline
- Compact, scales automatically to fit any number of players and any screen size
- Keeps the screen awake during a game

## Getting started

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.50 or newer, JDK 21, and an Android device or emulator.

```bash
flutter pub get
flutter run
```

To build a release APK with the shared family history (see below):

```bash
flutter build apk --release --dart-define-from-file=firebase_config.json
```

Without `--dart-define-from-file` the app still works, but keeps its history on the phone only.

The output APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Shared family history

Games are always saved on the phone first, then synced to [Firebase Firestore](https://firebase.google.com/docs/firestore). One phone creates a family and gets a 16-character family code; other phones join by entering it. There are no accounts: the code is the key, so treat it like a password and keep a written copy.

To set up the Firebase project (the free Spark plan is enough):

1. Create a project in the [Firebase console](https://console.firebase.google.com) and add a Firestore database in production mode.
2. Publish the contents of `firestore.rules` under Firestore → Rules.
3. Add an Android app with the package name `com.davenzyoka.dartcounter`.
4. Copy `firebase_config.example.json` to `firebase_config.json` (ignored by git) and fill it in from the app's `google-services.json`: `project_id`, `mobilesdk_app_id`, `current_key` and `project_number`, in that order.

To develop against a local database instead, run `firebase emulators:start --only firestore --project demo-dart-counter` and pass `--dart-define=FIRESTORE_EMULATOR=127.0.0.1:8080` along with placeholder values for the settings above.

## Offline voice

The offline recognizer uses a speech model that's too big for GitHub (131 MB). Fetch it once before building:

```bash
dart run tool/fetch_voice_model.dart
```

Without it the app still builds, and voice scoring uses the phone's own recognizer. The model is Parakeet TDT-CTC 110M by NVIDIA ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)), converted by [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx).

## Running tests

```bash
flutter test
```

## Project structure

- `lib/models/` — pure Dart game rules (scoring, bust/checkout detection, double-in/double-out), no Flutter dependency
- `lib/logic/` — checkout suggestion calculator and the calculator popup's expression evaluator
- `lib/state/` — `Provider`-based state management wrapping the game model, plus the saved history and its family sync
- `lib/voice/` — listening, through the phone's speech recognizer or the offline one; `lib/logic/voice_command.dart` turns the words into a score
- `lib/cloud/` — family codes and the Firestore connection
- `lib/screens/` and `lib/widgets/` — the UI

## Author

Developed by **David Chege**.
