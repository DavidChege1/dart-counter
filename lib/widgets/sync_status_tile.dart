import 'package:flutter/material.dart';

import '../models/dart_group.dart';
import '../state/history_store.dart';

/// Says plainly whether every game is safely in the group's history.
class SyncStatusTile extends StatelessWidget {
  final HistoryStore history;
  final DartGroup group;

  const SyncStatusTile({super.key, required this.history, required this.group});

  @override
  Widget build(BuildContext context) {
    final pending = history.pendingIn(group.code);
    final games = pending == 1 ? '1 game' : '$pending games';
    final name = group.name;
    final (icon, text) = switch ((history.isOnline(group.code), pending)) {
      (true, 0) => (Icons.cloud_done_outlined, 'All games are saved to $name'),
      (true, _) => (Icons.cloud_upload_outlined, 'Saving $games to $name…'),
      (false, 0) => (Icons.cloud_off_outlined, 'Offline. New games will be saved to $name later'),
      (false, _) => (Icons.cloud_off_outlined, 'Offline. $games waiting to be saved to $name'),
    };
    return ListTile(dense: true, leading: Icon(icon), title: Text(text));
  }
}
