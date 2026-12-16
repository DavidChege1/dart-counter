# Dart Counter

A simple, fast scorekeeping app for playing darts — built for casual games with friends, no professional darts experience required.

Built with [Flutter](https://flutter.dev), currently targeting Android.

## Features

- **501 and 301** game modes
- **Double-out** finishing (must land the last dart on a double)
- Optional **double-in** ("pub rules" — you must hit a double to open your score before points count)
- Quick-score keypad with one-tap buttons for common turn totals, plus a **built-in calculator** for adding up individual dart values
- **Voice scoring**: tap the microphone and say "one forty", "40 plus 12", "triple 20 plus 5", "miss", "bust" or "undo" (in English). Works offline. You can switch to the phone's own recognizer while it listens
- Tap any player to jump straight to them, skipping missed turns without extra taps
- Checkout suggestions, shown as a tappable one-tap finish
- Undo the last turn, even the winning one
- An unfinished game is kept if the app closes, ready to continue
- **Records**: a win table for everyone who has played, plus every past game with per-player stats
- Remembers player names, and offers a rematch with the first throw passed on
- Light and dark mode, following the phone's setting
- **Groups** — share games and a win table with your family, your friends, or both, each kept separate. Games are backed up to the cloud and still work offline. One-off games can stay on your phone only
- Compact, scales automatically to fit any number of players and any screen size
- Keeps the screen awake during a game
- Offers new versions itself, with a button that downloads and installs them

## Getting started

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.50 or newer, JDK 21, and an Android device or emulator.

```bash
flutter pub get
flutter run
```

To build a release APK with groups (see below):

```bash
flutter build apk --release --dart-define-from-file=firebase_config.json
```

Without `--dart-define-from-file` the app still works, but keeps all games on the phone only.

The output APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Signing

Phones only accept an update that's signed with the same key as the app they already have. The key isn't in this repository: builds read it through `android/key.properties`, which has `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. Without that file the app is signed with a debug key, which is fine for trying it out but not for sharing.

## Releasing an update

The app looks at this repository's latest [release](https://github.com/DavidChege1/dart-counter/releases) when it opens, and offers it if the version is newer. To send everyone an update:

1. Raise both numbers of `version` in `pubspec.yaml`, such as `1.5.0+8` to `1.5.1+9`.
2. Build it with the signing key and Firebase settings in place: `flutter build apk --release --target-platform android-arm,android-arm64 --dart-define-from-file=firebase_config.json`
3. Run `dart run tool/prepare_release.dart <folder>`. It puts the app and its `update.json` in that folder.
4. Create a release here with the tag `v1.5.1` and attach both files. Drafts and pre-releases aren't offered.

The app checks the download against the SHA-256 in `update.json`, and Android only installs it if the signature matches.

## Groups

Games are always saved on the phone first, then synced to [Firebase Firestore](https://firebase.google.com/docs/firestore). One phone creates a group and gets a 16-character code; other phones join by entering it. Anyone with the code can see the group's games and add to them, so treat it like a password and keep a written copy.

Nobody needs an account. Each phone gets a hidden id through Firebase's anonymous sign-in, and only the phone that saved a game, or the one that created the group, can delete it. Reinstalling the app gives the phone a new id. To give a group a new owner after that, change the `owner` field of its document in the Firebase console.

To set up the Firebase project (the free Spark plan is enough):

1. Create a project in the [Firebase console](https://console.firebase.google.com) and add a Firestore database in production mode.
2. Publish the contents of `firestore.rules` under Firestore → Rules.
3. Turn on the **Anonymous** provider under Authentication → Sign-in method.
4. Add an Android app with the package name `com.davenzyoka.dartcounter`.
5. Copy `firebase_config.example.json` to `firebase_config.json` (ignored by git) and fill it in from the app's `google-services.json`: `project_id`, `mobilesdk_app_id`, `current_key` and `project_number`, in that order.

To develop against a local database instead, run `firebase emulators:start --only firestore,auth --project demo-dart-counter` and pass `--dart-define=FIRESTORE_EMULATOR=127.0.0.1:8080 --dart-define=AUTH_EMULATOR=127.0.0.1:9099` along with placeholder values for the settings above.

## Offline voice

Voice scoring uses a speech model inside the app. It's too big for GitHub (131 MB). Fetch it once before building:

```bash
dart run tool/fetch_voice_model.dart
```

Without it, or on a phone that can't run it, voice scoring uses the phone's own recognizer. The model is Parakeet TDT-CTC 110M by NVIDIA ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)), converted by [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx).

## Running tests

```bash
flutter test
```

## Project structure

- `lib/models/` — pure Dart game rules (scoring, bust/checkout detection, double-in/double-out), no Flutter dependency
- `lib/logic/` — checkout suggestion calculator and the calculator popup's expression evaluator
- `lib/state/` — `Provider`-based state management wrapping the game model, plus the saved history and its group sync
- `lib/voice/` — listening, through the phone's speech recognizer or the offline one; `lib/logic/voice_command.dart` turns the words into a score
- `lib/cloud/` — group codes and the Firebase connection
- `lib/screens/` and `lib/widgets/` — the UI

## Author

Developed by **David Chege**.
