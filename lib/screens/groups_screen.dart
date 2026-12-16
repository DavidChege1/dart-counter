import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../cloud/group_code.dart';
import '../logic/game_summary.dart';
import '../models/dart_group.dart';
import '../state/history_store.dart';
import '../widgets/sync_status_tile.dart';
import 'add_games_screen.dart';

/// The groups this phone shares games with.
class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});

  Future<void> _enter(BuildContext context, _GroupDialog dialog) async {
    final navigator = Navigator.of(context);
    final group = await showDialog<DartGroup>(context: context, builder: (_) => dialog);
    if (group == null) return;
    await navigator.push(MaterialPageRoute(builder: (_) => _GroupScreen(code: group.code)));
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('Groups')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'A group is people who share one win table, like your family or Friday friends. '
            'Its games are kept online, so they survive a lost phone.',
          ),
          const SizedBox(height: 16),
          for (final group in history.groups)
            Card(
              child: ListTile(
                leading: const Icon(Icons.groups),
                title: Text(group.name),
                subtitle: Text(count(history.gamesIn(group.code).length, 'game')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => _GroupScreen(code: group.code))),
              ),
            ),
          const SizedBox(height: 16),
          if (history.cloudAvailable) ...[
            FilledButton.icon(
              onPressed: () => _enter(
                context,
                _GroupDialog(
                  title: 'Create a group',
                  label: 'Group name',
                  hint: 'For example, Family',
                  note: 'You\'ll get a code to share with the others.',
                  action: 'Create',
                  capitalization: TextCapitalization.sentences,
                  onSubmit: history.createGroup,
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Create a group'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _enter(
                context,
                _GroupDialog(
                  title: 'Join a group',
                  label: 'Group code',
                  hint: 'XXXX-XXXX-XXXX-XXXX',
                  note:
                      'Everyone in the group sees the names and scores of games you save to it. '
                      'Games already on this phone aren\'t added unless you choose them.',
                  action: 'Join',
                  capitalization: TextCapitalization.characters,
                  onSubmit: history.joinGroup,
                ),
              ),
              icon: const Icon(Icons.login),
              label: const Text('Join with a code'),
            ),
          ] else
            const Text(
              'Groups aren\'t available right now. Your games are saved on this phone.',
            ),
        ],
      ),
    );
  }
}

/// Asks for one line of text and stays open until [onSubmit] accepts it.
class _GroupDialog extends StatefulWidget {
  final String title, label, hint, note, action;
  final TextCapitalization capitalization;
  final Future<DartGroup> Function(String input) onSubmit;

  const _GroupDialog({
    required this.title,
    required this.label,
    required this.hint,
    required this.note,
    required this.action,
    required this.capitalization,
    required this.onSubmit,
  });

  @override
  State<_GroupDialog> createState() => _GroupDialogState();
}

class _GroupDialogState extends State<_GroupDialog> {
  final _input = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final group = await widget.onSubmit(_input.text);
      if (mounted) Navigator.of(context).pop(group);
    } on GroupException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _input,
              enabled: !_busy,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: widget.capitalization,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: widget.label,
                hintText: widget.hint,
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 16),
            _busy ? const LinearProgressIndicator() : Text(widget.note),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: _busy ? null : _submit, child: Text(widget.action)),
        ],
      ),
    );
  }
}

class _GroupScreen extends StatelessWidget {
  final String code;

  const _GroupScreen({required this.code});

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: GroupCode.format(code)));
    messenger.showSnackBar(
      const SnackBar(content: Text('Group code copied'), duration: Duration(seconds: 2)),
    );
  }

  Future<void> _confirmLeave(BuildContext context, HistoryStore history, DartGroup group) async {
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Leave ${group.name}?'),
        content: const Text(
          'The group keeps its games, and the ones saved on this phone stay here too. '
          'You\'ll need the group code to join again, so write it down first.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Leave')),
        ],
      ),
    );
    if (confirmed != true) return;
    navigator.pop();
    await history.leaveGroup(code);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = context.watch<HistoryStore>();
    final group = history.group(code);
    // Just left, and this screen is on its way out.
    if (group == null) return const Scaffold();
    final onPhone = history.gamesIn(null).length;
    return Scaffold(
      appBar: AppBar(title: Text(group.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SyncStatusTile(history: history, group: group),
          const SizedBox(height: 16),
          Text('Group code', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SelectableText(
              GroupCode.format(code),
              style: theme.textTheme.headlineSmall?.copyWith(fontFamily: 'monospace'),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Anyone with this code can see the group\'s games and add new ones, so share it only '
            'with people you play with. Write it down somewhere safe too: it\'s the only way '
            'back to the games if every phone is lost.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _copy(context),
            icon: const Icon(Icons.copy),
            label: const Text('Copy code'),
          ),
          if (onPhone > 0) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => AddGamesScreen(group: group))),
              icon: const Icon(Icons.playlist_add),
              label: const Text('Add games from this phone'),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _confirmLeave(context, history, group),
            child: const Text('Leave group'),
          ),
        ],
      ),
    );
  }
}
