import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/game_record.dart';
import 'cloud_history.dart';

/// [CloudHistory] on Firebase Firestore, stored as
/// `families/{code}/games/{gameId}`. Access is enforced by `firestore.rules`.
class FirestoreHistory implements CloudHistory {
  // Supplied at build time with --dart-define-from-file=firebase_config.json
  // (see README), which keeps the project's details out of the public repo.
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');

  /// `host:port` of a local Firestore emulator, for development only.
  static const _emulator = String.fromEnvironment('FIRESTORE_EMULATOR');

  final FirebaseFirestore _db;

  FirestoreHistory._(this._db);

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
      // HistoryRepository already keeps every game on the phone and retries
      // uploads, so a second offline copy here would only add confusion.
      db.settings = const Settings(persistenceEnabled: false);
      if (_emulator.isNotEmpty) {
        final parts = _emulator.split(':');
        db.useFirestoreEmulator(parts[0], int.parse(parts[1]));
      }
      return FirestoreHistory._(db);
    } catch (e) {
      debugPrint('Firebase unavailable: $e');
      return null;
    }
  }

  DocumentReference<Map<String, dynamic>> _family(String code) =>
      _db.collection('families').doc(code);

  CollectionReference<Map<String, dynamic>> _games(String code) =>
      _family(code).collection('games');

  @override
  Future<bool> familyExists(String code) async =>
      (await _family(code).get(const GetOptions(source: Source.server))).exists;

  @override
  Future<void> createFamily(String code) =>
      _family(code).set({'createdAt': FieldValue.serverTimestamp()});

  @override
  Stream<CloudSnapshot> watch(String code) =>
      _games(code).snapshots(includeMetadataChanges: true).map((snapshot) {
        final games = <CloudGame>[];
        for (final doc in snapshot.docs) {
          // Our own uploads show up here before the server has them.
          if (doc.metadata.hasPendingWrites) continue;
          try {
            final data = doc.data();
            games.add(CloudGame(GameRecord.fromJson(data), deleted: data['deleted'] == true));
          } catch (e) {
            debugPrint('Skipping unreadable game ${doc.id}: $e');
          }
        }
        return CloudSnapshot(games, online: !snapshot.metadata.isFromCache);
      });

  @override
  Future<void> save(String code, CloudGame game) =>
      _games(code).doc(game.record.id).set({...game.record.toJson(), 'deleted': game.deleted});
}
