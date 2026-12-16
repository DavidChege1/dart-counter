import 'dart:math';
import 'dart:typed_data';

enum PhraseState { waiting, speaking, finished }

/// Works out when someone has started and stopped speaking, from how loud the
/// sound is compared with the rest of the recording. Takes 16 kHz mono audio.
class PhraseDetector {
  static const sampleRate = 16000;
  static const _frame = 480; // 30 ms
  static const _framesPerSecond = sampleRate / _frame;

  /// How long a pause ends the phrase. Long enough to add up the next dart.
  final double pauseSeconds;

  final _samples = <Int16List>[];
  final _levels = <double>[];
  int? _oddByte;
  double _frameSum = 0;
  int _frameCount = 0;
  int _first = -1;
  int _last = -1;

  PhraseDetector({this.pauseSeconds = 1.5});

  double get seconds => _levels.length / _framesPerSecond;
  bool get heardSpeech => _first >= 0;

  /// Adds 16-bit little-endian audio and says where the phrase has got to.
  PhraseState add(Uint8List bytes) {
    final samples = _toSamples(bytes);
    _samples.add(samples);
    for (final s in samples) {
      _frameSum += s * s;
      if (++_frameCount == _frame) {
        _levels.add(sqrt(_frameSum / _frame));
        _frameSum = 0;
        _frameCount = 0;
      }
    }
    _findSpeech();
    if (!heardSpeech) return PhraseState.waiting;
    final pause = (_levels.length - 1 - _last) / _framesPerSecond;
    return pause >= pauseSeconds ? PhraseState.finished : PhraseState.speaking;
  }

  Int16List _toSamples(Uint8List bytes) {
    // Phones may split a sample across two chunks.
    final all = _oddByte == null ? bytes : Uint8List.fromList([_oddByte!, ...bytes]);
    _oddByte = all.length.isOdd ? all.last : null;
    final data = ByteData.sublistView(all);
    return Int16List.fromList([
      for (var i = 0; i + 1 < all.length; i += 2) data.getInt16(i, Endian.little),
    ]);
  }

  /// Looks at the whole recording each time, so it copes with someone who
  /// speaks before there has been any quiet to compare with.
  void _findSpeech() {
    _first = _last = -1;
    if (_levels.length < 10) return;
    final smooth = [
      for (var i = 0; i < _levels.length; i++)
        _average(_levels, max(0, i - 2), min(_levels.length, i + 3)),
    ];
    final sorted = [...smooth]..sort();
    final quiet = sorted[(sorted.length * 0.1).floor()];
    final loud = sorted[(sorted.length * 0.95).floor()];
    final threshold = [150.0, quiet * 1.7, loud * 0.2].reduce(max);
    var count = 0;
    for (var i = 0; i < smooth.length; i++) {
      if (smooth[i] < threshold) continue;
      if (_first < 0) _first = i;
      _last = i;
      count++;
    }
    // A thud or a click is over too quickly to be a word.
    if (count < 9) _first = _last = -1;
  }

  static double _average(List<double> values, int from, int to) {
    var sum = 0.0;
    for (var i = from; i < to; i++) {
      sum += values[i];
    }
    return sum / (to - from);
  }

  /// The phrase with a little room either side, scaled to -1 to 1. The whole
  /// recording if no speech stood out.
  Float32List phrase() {
    final all = [for (final chunk in _samples) ...chunk];
    const room = 0.5 * sampleRate;
    final from = heardSpeech ? max(0, _first * _frame - room.round()) : 0;
    final to = heardSpeech ? min(all.length, (_last + 1) * _frame + room.round()) : all.length;
    return Float32List.fromList([for (var i = from; i < to; i++) all[i] / 32768]);
  }
}
