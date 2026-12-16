import 'package:flutter/material.dart';

import '../state/history_store.dart';

/// Says plainly whether every game is safely in the family history.
class SyncStatusTile extends StatelessWidget {
  final HistoryStore history;

  const SyncStatusTile({super.key, required this.history});

  @override
  Widget build(BuildContext context) {
    final pending = history.pendingCount;
    final games = pending == 1 ? '1 game' : '$pending games';
    final (icon, text) = switch ((history.isOnline, pending)) {
      (true, 0) => (Icons.cloud_done_outlined, 'All games are saved to your family'),
      (true, _) => (Icons.cloud_upload_outlined, 'Saving $games to your family…'),
      (false, 0) => (Icons.cloud_off_outlined, 'Offline. New games will be saved to your family later'),
      (false, _) => (Icons.cloud_off_outlined, 'Offline. $games waiting to be saved to your family'),
    };
    return ListTile(dense: true, leading: Icon(icon), title: Text(text));
  }
}
