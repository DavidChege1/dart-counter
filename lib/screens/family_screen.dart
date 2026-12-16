import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../cloud/family_code.dart';
import '../state/history_store.dart';
import '../widgets/sync_status_tile.dart';

/// Create, join or leave the family whose history this phone shares.
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryStore>();
    final code = history.familyCode;
    return Scaffold(
      appBar: AppBar(title: const Text('Family')),
      body: code != null
          ? _JoinedView(history: history, code: code)
          : history.cloudAvailable
          ? _JoinView(history: history)
          : const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Family sharing isn\'t available right now. '
                'Your games are saved on this phone only.',
              ),
            ),
    );
  }
}

class _JoinedView extends StatelessWidget {
  final HistoryStore history;
  final String code;

  const _JoinedView({required this.history, required this.code});

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: FamilyCode.format(code)));
    messenger.showSnackBar(const SnackBar(content: Text('Family code copied')));
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this family?'),
        content: const Text(
          'New games will be saved on this phone only. '
          'You\'ll need the family code to join again, so write it down first.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Leave')),
        ],
      ),
    );
    if (confirmed == true) await history.leaveFamily();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SyncStatusTile(history: history),
        const SizedBox(height: 16),
        Text('Family code', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SelectableText(
            FamilyCode.format(code),
            style: theme.textTheme.headlineSmall?.copyWith(fontFamily: 'monospace'),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Enter this code on each family phone. Write it down somewhere safe too: '
          'it\'s the only way back to your games if every phone is lost. '
          'Anyone with the code can see, add and delete games.',
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => _copy(context),
          icon: const Icon(Icons.copy),
          label: const Text('Copy code'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: () => _confirmLeave(context), child: const Text('Leave family')),
      ],
    );
  }
}

class _JoinView extends StatefulWidget {
  final HistoryStore history;

  const _JoinView({required this.history});

  @override
  State<_JoinView> createState() => _JoinViewState();
}

class _JoinViewState extends State<_JoinView> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await action();
    } on FamilyException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Share one game history across your family\'s phones, and keep it safe if a phone is lost. '
          'Games already on this phone will be added to it.',
        ),
        const SizedBox(height: 24),
        Text('Join your family', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        TextField(
          controller: _code,
          enabled: !_busy,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Family code',
            hintText: 'XXXX-XXXX-XXXX-XXXX',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _busy ? null : () => _run(() => widget.history.joinFamily(_code.text)),
          child: const Text('Join family'),
        ),
        const SizedBox(height: 24),
        Text('First phone in the family?', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _busy ? null : () => _run(widget.history.createFamily),
          child: const Text('Create a family'),
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ),
      ],
    );
  }
}
