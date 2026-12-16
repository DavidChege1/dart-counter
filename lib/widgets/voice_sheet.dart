import 'package:flutter/material.dart';

import '../logic/voice_command.dart';
import '../state/voice_choice.dart';
import '../voice/speech_listener.dart';

/// Listens for a turn and shows what was understood, then returns it. Returns
/// null if the player cancels. [playerName] and [score] are whose turn it is
/// and what they have left.
Future<VoiceCommand?> showVoiceSheet(
  BuildContext context, {
  required VoiceChoice voice,
  required String playerName,
  required int score,
}) => showModalBottomSheet<VoiceCommand>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _VoiceSheet(voice: voice, playerName: playerName, score: score),
);

class _VoiceSheet extends StatefulWidget {
  final VoiceChoice voice;
  final String playerName;
  final int score;

  const _VoiceSheet({required this.voice, required this.playerName, required this.score});

  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<_VoiceSheet> with SingleTickerProviderStateMixin {
  /// Time to spot a mishearing before the command goes through by itself.
  late final _countdown =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2500),
          // This is a time limit, so "reduce motion" must not shorten it.
          animationBehavior: AnimationBehavior.preserve,
        )
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _accept();
        });

  /// Counts up with each try, so a stopped one can't answer for the next.
  int _attempt = 0;
  late SpeechListener _listener;
  bool _listening = false;
  bool _processing = false;
  String _words = '';
  VoiceCommand? _command;
  String? _message;

  /// The offline recognizer failed, so the phone's own took over.
  bool _fellBack = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void dispose() {
    _listener.cancel();
    _countdown.dispose();
    super.dispose();
  }

  Future<void> _listen() async {
    final attempt = ++_attempt;
    final engine = widget.voice.engine;
    _listener = widget.voice.listener;
    _countdown.reset();
    setState(() {
      _listening = true;
      _processing = false;
      _words = '';
      _command = null;
      _message = null;
    });
    final outcome = await _listener.listen(
      onWords: (words) {
        if (mounted && attempt == _attempt) setState(() => _words = words);
      },
      onProcessing: () {
        if (mounted && attempt == _attempt) setState(() => _processing = true);
      },
    );
    if (!mounted || attempt != _attempt) return;
    if (engine == VoiceEngine.offline &&
        outcome is SpeechFailed &&
        outcome.problem == SpeechProblem.unavailable) {
      widget.voice.fallBack();
      _fellBack = true;
      return _listen();
    }
    setState(() {
      _listening = false;
      switch (outcome) {
        case SpeechHeard(:final guesses):
          _words = guesses.first;
          _command = parseVoiceCommand(guesses);
          if (_command == null) {
            _message = 'That didn\'t sound like a score.';
          } else if (_command is BustCommand && widget.score > 181) {
            _command = null;
            _message = '${widget.playerName} can\'t bust with ${widget.score} left.';
          }
        case SpeechFailed(:final problem):
          _message = switch (problem) {
            SpeechProblem.nothingHeard => 'I didn\'t hear anything.',
            SpeechProblem.noPermission =>
              'Dart Counter needs the microphone. Allow it in your phone\'s settings, '
                  'under Apps.',
            SpeechProblem.noInternet => 'Your phone needs internet to understand speech.',
            SpeechProblem.unavailable => 'Voice isn\'t available on this phone right now.',
          };
      }
    });
    if (_command != null) _countdown.forward();
  }

  Future<void> _choose(VoiceEngine engine) async {
    _attempt++; // Drops whatever the other one was hearing.
    _fellBack = false;
    await _listener.cancel();
    await widget.voice.choose(engine);
    if (mounted) await _listen();
  }

  void _accept() {
    // The countdown can finish while the sheet is already closing.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.of(context).pop(_command);
  }

  @override
  Widget build(BuildContext context) {
    final command = _command;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: SizedBox(
          width: double.infinity,
          child: command != null
              ? _buildUnderstood(context, command)
              : _listening
              ? _buildListening(context)
              : _buildProblem(context),
        ),
      ),
    );
  }

  Widget _buildListening(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 40,
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Icon(Icons.mic, size: 40, color: theme.colorScheme.onPrimaryContainer),
        ),
        const SizedBox(height: 16),
        Text(
          _processing ? 'Working it out…' : 'Listening to ${widget.playerName}…',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (_fellBack)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Offline voice didn\'t work, so this is your phone\'s own. Please say it again.',
              textAlign: TextAlign.center,
            ),
          ),
        Text(
          _words.isEmpty ? 'Say "one forty", "40 plus 12" or "triple 20 plus 5"' : _words,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _processing ? null : () => _listener.finish(),
          child: const Text('Done talking'),
        ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        if (widget.voice.canChoose) _buildEngines(),
      ],
    );
  }

  Widget _buildEngines() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: SegmentedButton<VoiceEngine>(
      segments: [
        for (final engine in VoiceEngine.values)
          ButtonSegment(value: engine, label: Text(engine.label)),
      ],
      selected: {widget.voice.engine},
      onSelectionChanged: (chosen) => _choose(chosen.single),
    ),
  );

  Widget _buildUnderstood(BuildContext context, VoiceCommand command) {
    final theme = Theme.of(context);
    final (title, detail) = switch (command) {
      ScoreCommand(total: 0) => ('Miss', ''),
      ScoreCommand(:final total, :final working) => ('$total', working == '$total' ? '' : working),
      BustCommand() => ('Bust', ''),
      UndoCommand() => ('Undo', 'Takes back the last turn'),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (command is! UndoCommand) Text(widget.playerName, style: theme.textTheme.titleLarge),
        Text(title, style: theme.textTheme.displayLarge),
        if (detail.isNotEmpty) Text(detail, style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: _countdown,
          builder: (_, _) => LinearProgressIndicator(value: 1 - _countdown.value),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(onPressed: _listen, child: const Text('Say it again')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _accept,
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.tertiaryContainer,
                  foregroundColor: theme.colorScheme.onTertiaryContainer,
                ),
                child: const Text('Correct'),
              ),
            ),
          ],
        ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
      ],
    );
  }

  Widget _buildProblem(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.mic_off, size: 48, color: theme.colorScheme.error),
        const SizedBox(height: 16),
        Text(
          _message ?? '',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        if (_words.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('I heard "$_words"', textAlign: TextAlign.center),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: _listen, child: const Text('Try again')),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        if (widget.voice.canChoose) _buildEngines(),
      ],
    );
  }
}
