import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

class Ringtone {
  static AudioPlayer? _p;
  static Uint8List? _in, _back;

  static Future<void> startIncoming() => _start(_in ??= _build(incoming: true));
  static Future<void> startRingback() => _start(_back ??= _build(incoming: false));

  static Future<void> _start(Uint8List bytes) async {
    await stop();
    try {
      final p = AudioPlayer();
      _p = p;
      await p.setReleaseMode(ReleaseMode.loop);
      await p.play(BytesSource(bytes), volume: 1.0);
    } catch (_) {}
  }

  static Future<void> stop() async {
    final p = _p;
    _p = null;
    if (p == null) return;
    try {
      await p.stop();
      await p.dispose();
    } catch (_) {}
  }

  static Uint8List _build({required bool incoming}) {
    const sr = 22050;
    // [ফ্রিকোয়েন্সি, শুরুর সময় ms]
    final seq = incoming
        ? <List<num>>[
            [659, 0], [784, 200], [1047, 400], [988, 600], [784, 800], [880, 1000],
            [659, 1250], [784, 1450], [1047, 1650], [1319, 1900], [1175, 2200],
            [1047, 2450], [784, 2700],
          ]
        : <List<num>>[[880, 0], [1175, 260], [880, 1200], [1175, 1460]];
    final totalMs = incoming ? 3600 : 3200;
    final buf = List<double>.filled(sr * totalMs ~/ 1000, 0.0);
    for (final n in seq) {
      final f = n[0].toDouble();
      final start = sr * n[1].toInt() ~/ 1000;
      final len = sr * (incoming ? 700 : 600) ~/ 1000;
      for (int i = 0; i < len && start + i < buf.length; i++) {
        final t = i / sr;
        final env = exp(-t * (incoming ? 5.5 : 4.0)) * min(1.0, i / (sr * 0.004));
        final v = sin(2 * pi * f * t) +
            0.35 * sin(2 * pi * f * 2 * t) * exp(-t * 3) +
            0.12 * sin(2 * pi * f * 3 * t) * exp(-t * 6);
        buf[start + i] += v * env * 0.3;
      }
    }
    final dataLen = buf.length * 2;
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
    for (int i = 0; i < buf.length; i++) {
      final s = (buf[i].clamp(-1.0, 1.0) * 32767).round();
      b.setInt16(44 + i * 2, s, Endian.little);
    }
    return b.buffer.asUint8List();
  }
}
