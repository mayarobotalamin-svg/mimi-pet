import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

enum Snd { feed, play, sleep, wake, poke, annoyed, angry, shy, send, receive, birthday }

class _N {
  final double f0, f1;
  final int ms;
  final double vol;
  const _N(this.f0, this.f1, this.ms, [this.vol = 0.6]);
}

class Sfx {
  static bool enabled = true;
  static final Map<Snd, Uint8List> _cache = {};

  static Future<void> play(Snd s) async {
    if (!enabled) return;
    try {
      final bytes = _cache.putIfAbsent(s, () => _wav(_notes(s)));
      final p = AudioPlayer();
      p.onPlayerComplete.listen((_) => p.dispose());
      await p.play(BytesSource(bytes), volume: 0.8);
    } catch (_) {}
  }

  static List<_N> _notes(Snd s) {
    switch (s) {
      case Snd.feed:
        return const [_N(500, 800, 90), _N(0, 0, 30), _N(600, 950, 90), _N(0, 0, 30), _N(700, 1200, 150)];
      case Snd.play:
        return const [_N(523, 523, 90), _N(659, 659, 90), _N(784, 784, 90), _N(1047, 1047, 200)];
      case Snd.sleep:
        return const [_N(659, 659, 260, 0.4), _N(523, 523, 260, 0.4), _N(440, 440, 260, 0.35), _N(330, 330, 420, 0.3)];
      case Snd.wake:
        return const [_N(392, 392, 110), _N(523, 523, 110), _N(659, 659, 110), _N(784, 784, 220)];
      case Snd.poke:
        return const [_N(750, 500, 90)];
      case Snd.annoyed:
        return const [_N(320, 250, 180, 0.5)];
      case Snd.angry:
        return const [_N(200, 160, 160, 0.6), _N(0, 0, 40), _N(190, 140, 260, 0.6)];
      case Snd.shy:
        return const [_N(880, 1175, 100, 0.4), _N(1175, 1175, 160, 0.35)];
      case Snd.send:
        return const [_N(600, 900, 70, 0.45)];
      case Snd.receive:
        return const [_N(880, 880, 90, 0.5), _N(1175, 1175, 150, 0.5)];
      case Snd.birthday:
        return const [
          _N(392, 392, 170, 0.5), _N(0, 0, 30), _N(392, 392, 110, 0.5), _N(440, 440, 300, 0.5),
          _N(392, 392, 300, 0.5), _N(523, 523, 300, 0.5), _N(494, 494, 560, 0.5),
        ];
    }
  }

  static Uint8List _wav(List<_N> notes) {
    const sr = 22050;
    final samples = <int>[];
    for (final n in notes) {
      final count = sr * n.ms ~/ 1000;
      double phase = 0;
      for (int i = 0; i < count; i++) {
        if (n.f0 == 0) {
          samples.add(0);
          continue;
        }
        final prog = i / count;
        final f = n.f0 + (n.f1 - n.f0) * prog;
        phase += 2 * pi * f / sr;
        final attack = min(1.0, i / (sr * 0.008));
        final decay = pow(1 - prog, 1.4).toDouble();
        final v = (sin(phase) + 0.25 * sin(2 * phase)) / 1.25;
        samples.add((v * attack * decay * n.vol * 32767).round());
      }
    }
    final dataLen = samples.length * 2;
    final b = ByteData(44 + dataLen);
    void str(int o, String s) {
      for (int i = 0; i < s.length; i++) {
        b.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    b.setUint32(4, 36 + dataLen, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little);
    b.setUint16(22, 1, Endian.little);
    b.setUint32(24, sr, Endian.little);
    b.setUint32(28, sr * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    str(36, 'data');
    b.setUint32(40, dataLen, Endian.little);
    for (int i = 0; i < samples.length; i++) {
      b.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return b.buffer.asUint8List();
  }
}
