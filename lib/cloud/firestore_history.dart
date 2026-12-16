import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/dart_group.dart';
import '../models/game_record.dart';
import 'cloud_history.dart';

/// [CloudHistory] on Firebase Firestore, stored as
/// `groups/{code}/games/{gameId}`. Access is enforced by `firestore.rules`.
///
/// Each phone signs in anonymously, which gives it a hidden id without anyone
/// making an account. A reinstalled app gets a new one.
class FirestoreHistory implements CloudHistory {
  // Supplied at build time with --dart-define-from-file=firebase_config.json
  // (see README), which keeps the project's details out of the public repo.
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');

  /// `host:port` of the local Firebase emulators, for development only.
  static const _firestoreEmulator = String.fromEnvironment('FIRESTORE_EMULATOR');
  static const _authEmulator = String.fromEnvironment('AUTH_EMULATOR');

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  Future<void>? _signingIn;

  FirestoreHistory._(this._db, this._auth);

  /// Null when this build has no Firebase project, or Firebase won't start.
  /// The app then simply keeps its history on the phone.
  static Future<FirestoreHistory?> connect() async {
    if (_projectId.isEmpty || _appId.isEmpty || _apiKey.isEmpty) return null;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          projectId: _projectId,
          appId: _appId,
          apiKey: _apiKey,
          messagingSenderId: _senderId,
        ),
      );
      final db = FirebaseFirestore.instance;
      final auth = FirebaseAuth.instance;
      // HistoryRepository already keeps every game on the phone and retries
      // uploads, so a second offline copy here would only add confusion.
      db.settings = const Settings(persistenceEnabled: false);
      if (_firestoreEmulator.isNotEmpty) {
        final (host, port) = _address(_firestoreEmulator);
        db.useFirestoreEmulator(host, port);
      }
      if (_authEmulator.isNotEmpty) {
        final (host, port) = _address(_authEmulator);
        await auth.useAuthEmulator(host, port);
      }
      // Waits for the sign-in saved on this phone, if there is one.
      await auth.authStateChanges().first;
      return FirestoreHistory._(db, auth);
    } catch (e) {
      debugPrint('Firebase unavailable: $e');
      return null;
    }
  }

  static (String, int) _address(String hostAndPort) {
    final parts = hostAndPort.split(':');
    return (parts[0], int.parse(parts[1]));
  }

  @override
  String? get userId => _auth.currentUser?.uid;

  /// Needs internet the first time only. Runs once at a time, so a phone
  /// can't end up with two ids.
  Future<void> _signIn() async {
    if (_auth.currentUser != null) return;
    try {
      await (_signingIn ??= _auth.signInAnonymously());
    } finally {
      _signingIn = null;
    }
  }

  DocumentReference<Map<String, dynamic>> _group(String code) => _db.collection('groups').doc(code);

  CollectionReference<Map<String, dynamic>> _games(String code) => _group(code).collection('games');

  @override
  Future<DartGroup?> findGroup(String code) async {
    await _signIn();
    final data = (await _group(code).get(const GetOptions(source: Source.server))).data();
    if (data == null) return null;
    return DartGroup(code: code, name: data['name'] as String, owner: data['owner'] as String);
  }

  @override
  Future<DartGroup> createGroup(String code, String name) async {
    await _signIn();
    final group = DartGroup(code: code, name: name, owner: userId!);
    await _group(code).set({
      'name': group.name,
      'owner': group.owner,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return group;
  }

  @override
  Stream<CloudSnapshot> watch(String code) async* {
    await _signIn();
    yield* _games(code).snapshots(includeMetadataChanges: true).map((snapshot) {
      final games = <CloudGame>[];
      for (final doc in snapshot.docs) {
        // Our own uploads show up here before the server has them.
        if (doc.metadata.hasPendingWrites) continue;
        try {
          final data = doc.data();
          games.add(
            CloudGame(
              GameRecord.fromJson(data),
              deleted: data['deleted'] == true,
              savedBy: data['savedBy'] as String?,
            ),
          );
        } catch (e) {
          debugPrint('Skipping unreadable game ${doc.id}: $e');
        }
      }
      return CloudSnapshot(games, online: !snapshot.metadata.isFromCache);
    });
  }

  @override
  Future<void> save(String code, CloudGame game) async {
    await _signIn();
    await _games(code).doc(game.record.id).set({
      ...game.record.toJson(),
      'deleted': game.deleted,
      'savedBy': game.savedBy ?? userId,
    });
  }
}
