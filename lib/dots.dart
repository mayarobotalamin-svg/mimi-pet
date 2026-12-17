import 'dart:math';
import 'package:flutter/material.dart';

// ৫×৫ বিন্দু, ৪×৪ বক্স।
// দাগ ০-১৯ = আড়াআড়ি (সারি r, কলাম c => r*4+c), ২০-৩৯ = খাড়া (২০ + r*5 + c)
const _pink = Color(0xFFD9446F);
const _blue = Color(0xFF1E88E5);

List<int> _boxEdges(int r, int c) =>
    [r * 4 + c, (r + 1) * 4 + c, 20 + r * 5 + c, 20 + r * 5 + c + 1];

class DotsState {
  final List<int> edges = List<int>.filled(40, 0);
  final List<int> boxes = List<int>.filled(16, 0);
  int turn = 0;
  int s1 = 0, s2 = 0;
}

DotsState dotsState(List<String> moves) {
  final s = DotsState();
  for (final m in moves) {
    final e = int.tryParse(m);
    if (e == null || e < 0 || e >= 40 || s.edges[e] != 0) continue;
    s.edges[e] = s.turn + 1;
    var got = 0;
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        if (s.boxes[r * 4 + c] == 0 && _boxEdges(r, c).every((x) => s.edges[x] != 0)) {
          s.boxes[r * 4 + c] = s.turn + 1;
          got++;
        }
      }
    }
    if (got > 0) {
      if (s.turn == 0) {
        s.s1 += got;
      } else {
        s.s2 += got;
      }
    } else {
      s.turn = 1 - s.turn;
    }
  }
  return s;
}

String? dotsResult(List<String> moves) {
  final s = dotsState(moves);
  if (s.s1 + s.s2 < 16) return null;
  if (s.s1 > s.s2) return 'first';
  if (s.s2 > s.s1) return 'second';
  return 'draw';
}

int dotsTurn(List<String> moves) {
  if (dotsResult(moves) != null) return -1;
  return dotsState(moves).turn;
}

// ---------------- বট ----------------
String? dotsBotMove(List<String> moves) {
  final s = dotsState(moves);
  final free = [for (var i = 0; i < 40; i++) if (s.edges[i] == 0) i];
  if (free.isEmpty) return null;
  final rnd = Random();

  int sidesOf(int r, int c, List<int> ed) => _boxEdges(r, c).where((x) => ed[x] != 0).length;

  final completing = <int>[];
  final gives = <int, int>{};
  for (final e in free) {
    final ed = List<int>.from(s.edges);
    ed[e] = 1;
    var completes = 0, give = 0;
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        if (s.boxes[r * 4 + c] != 0) continue;
        if (!_boxEdges(r, c).contains(e)) continue;
        final n = sidesOf(r, c, ed);
        if (n == 4) {
          completes++;
        } else if (n == 3) {
          give++;
        }
      }
    }
    if (completes > 0) completing.add(e);
    gives[e] = give;
  }
  if (completing.isNotEmpty) return '${completing[rnd.nextInt(completing.length)]}';
  final safe = free.where((e) => gives[e] == 0).toList();
  if (safe.isNotEmpty) return '${safe[rnd.nextInt(safe.length)]}';
  var minG = 99;
  for (final e in free) {
    if (gives[e]! < minG) minG = gives[e]!;
  }
  final least = free.where((e) => gives[e] == minG).toList();
  return '${least[rnd.nextInt(least.length)]}';
}

// ---------------- বোর্ড ----------------
List<Offset> _ends(int e, double pad, double gap) {
  if (e < 20) {
    final r = e ~/ 4, c = e % 4;
    return [Offset(pad + c * gap, pad + r * gap), Offset(pad + (c + 1) * gap, pad + r * gap)];
  }
  final k = e - 20;
  final r = k ~/ 5, c = k % 5;
  return [Offset(pad + c * gap, pad + r * gap), Offset(pad + c * gap, pad + (r + 1) * gap)];
}

Offset _mid(int e, double pad, double gap) {
  final p = _ends(e, pad, gap);
  return Offset((p[0].dx + p[1].dx) / 2, (p[0].dy + p[1].dy) / 2);
}

class _DotsPainter extends CustomPainter {
  final DotsState s;
  final double pad, gap;
  _DotsPainter(this.s, this.pad, this.gap);

  @override
  void paint(Canvas cv, Size size) {
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        final o = s.boxes[r * 4 + c];
        if (o == 0) continue;
        cv.drawRect(
          Rect.fromLTWH(pad + c * gap, pad + r * gap, gap, gap),
          Paint()..color = (o == 1 ? _pink : _blue).withOpacity(0.28),
        );
      }
    }
    for (var e = 0; e < 40; e++) {
      final p = _ends(e, pad, gap);
      final o = s.edges[e];
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = o == 0 ? 2 : 7
        ..color = o == 0 ? Colors.black12 : (o == 1 ? _pink : _blue);
      cv.drawLine(p[0], p[1], paint);
    }
    final dot = Paint()..color = const Color(0xFF4A2B3A);
    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 5; c++) {
        cv.drawCircle(Offset(pad + c * gap, pad + r * gap), 6, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotsPainter old) => true;
}

class DotsView extends StatelessWidget {
  final List<String> moves;
  final bool enabled;
  final void Function(String) onMove;
  const DotsView({super.key, required this.moves, required this.enabled, required this.onMove});

  @override
  Widget build(BuildContext context) {
    final s = dotsState(moves);
    return LayoutBuilder(builder: (ctx, box) {
      final size = min(box.maxWidth, max(120.0, box.maxHeight - 40));
      final pad = size * 0.1;
      final gap = (size - 2 * pad) / 4;
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Text('🔴 ${s.s1}   –   ${s.s2} 🔵',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: GestureDetector(
            onTapUp: (d) {
              if (!enabled) return;
              int? best;
              var bd = gap * 0.5;
              for (var e = 0; e < 40; e++) {
                if (s.edges[e] != 0) continue;
                final dist = (_mid(e, pad, gap) - d.localPosition).distance;
                if (dist < bd) {
                  bd = dist;
                  best = e;
                }
              }
              if (best != null) onMove('$best');
            },
            child: CustomPaint(
              size: Size(size, size),
              painter: _DotsPainter(s, pad, gap),
            ),
          ),
        ),
      ]);
    });
  }
}
