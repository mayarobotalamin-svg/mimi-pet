import 'dart:math';
import 'package:flutter/material.dart';

// চাল দুই ধরনের: 'd৫' = ছক্কায় ৫ পড়ল, 'p২' = ২ নম্বর গুটি চালা হলো
// গুটির অবস্থান (rel): -1 = ঘরে, ০-৫০ = বাইরের পথ, ৫১-৫৫ = নিজের শেষ পথ, ৫৬ = পৌঁছে গেছে
const _pink = Color(0xFFD9446F);
const _blue = Color(0xFF1E88E5);

const _ring = <List<int>>[
  [6, 1], [6, 2], [6, 3], [6, 4], [6, 5],
  [5, 6], [4, 6], [3, 6], [2, 6], [1, 6], [0, 6],
  [0, 7], [0, 8],
  [1, 8], [2, 8], [3, 8], [4, 8], [5, 8],
  [6, 9], [6, 10], [6, 11], [6, 12], [6, 13], [6, 14],
  [7, 14], [8, 14],
  [8, 13], [8, 12], [8, 11], [8, 10], [8, 9],
  [9, 8], [10, 8], [11, 8], [12, 8], [13, 8], [14, 8],
  [14, 7], [14, 6],
  [13, 6], [12, 6], [11, 6], [10, 6], [9, 6],
  [8, 5], [8, 4], [8, 3], [8, 2], [8, 1], [8, 0],
  [7, 0], [6, 0],
];
const _h0 = <List<int>>[[7, 1], [7, 2], [7, 3], [7, 4], [7, 5]];
const _h1 = <List<int>>[[7, 13], [7, 12], [7, 11], [7, 10], [7, 9]];
const ludoSafe = {0, 8, 13, 21, 26, 34, 39, 47};

const _base = <List<Offset>>[
  [Offset(2, 2), Offset(4, 2), Offset(2, 4), Offset(4, 4)],
  [Offset(11, 11), Offset(13, 11), Offset(11, 13), Offset(13, 13)],
];

int _abs(int p, int rel) => ((p == 0 ? 0 : 26) + rel) % 52;

class LudoState {
  List<List<int>> pos = [
    [-1, -1, -1, -1],
    [-1, -1, -1, -1]
  ];
  int turn = 0;
  int? roll;
  int lastRoll = 0;
  int lastBy = 0;
  int? winner;
  List<int> legal = [];
}

List<int> _legal(List<List<int>> pos, int turn, int roll) {
  final out = <int>[];
  for (var i = 0; i < 4; i++) {
    final p = pos[turn][i];
    if (p == 56) continue;
    if (p == -1) {
      if (roll == 6) out.add(i);
    } else if (p + roll <= 56) {
      out.add(i);
    }
  }
  return out;
}

bool _apply(List<List<int>> pos, int turn, int i, int roll) {
  final cur = pos[turn][i];
  final np = cur == -1 ? 0 : cur + roll;
  pos[turn][i] = np;
  var cap = false;
  if (np <= 50) {
    final a = _abs(turn, np);
    if (!ludoSafe.contains(a)) {
      for (var j = 0; j < 4; j++) {
        final q = pos[1 - turn][j];
        if (q >= 0 && q <= 50 && _abs(1 - turn, q) == a) {
          pos[1 - turn][j] = -1;
          cap = true;
        }
      }
    }
  }
  return cap;
}

LudoState ludoState(List<String> moves) {
  final s = LudoState();
  for (final m in moves) {
    if (s.winner != null) break;
    if (m.startsWith('d')) {
      if (s.roll != null) continue;
      final r = int.tryParse(m.substring(1));
      if (r == null || r < 1 || r > 6) continue;
      s.lastRoll = r;
      s.lastBy = s.turn;
      final lg = _legal(s.pos, s.turn, r);
      if (lg.isEmpty) {
        s.turn = 1 - s.turn;
      } else {
        s.roll = r;
      }
    } else if (m.startsWith('p')) {
      final r = s.roll;
      final i = int.tryParse(m.substring(1));
      if (r == null || i == null || i < 0 || i > 3) continue;
      if (!_legal(s.pos, s.turn, r).contains(i)) continue;
      final cap = _apply(s.pos, s.turn, i, r);
      s.roll = null;
      if (s.pos[s.turn].every((x) => x == 56)) {
        s.winner = s.turn;
        break;
      }
      if (!(r == 6 || cap)) s.turn = 1 - s.turn;
    }
  }
  s.legal = s.roll == null ? [] : _legal(s.pos, s.turn, s.roll!);
  return s;
}

String? ludoResult(List<String> moves) {
  final s = ludoState(moves);
  if (s.winner == null) return null;
  return s.winner == 0 ? 'first' : 'second';
}

int ludoTurn(List<String> moves) {
  final s = ludoState(moves);
  return s.winner != null ? -1 : s.turn;
}

// ---------------- বট ----------------
String? ludoBotMove(List<String> moves) {
  final s = ludoState(moves);
  if (s.winner != null) return null;
  final rnd = Random();
  if (s.roll == null) return 'd${1 + rnd.nextInt(6)}';
  final r = s.roll!;
  final t = s.turn;
  var best = -1;
  var pick = s.legal.first;
  for (final i in s.legal) {
    var sc = rnd.nextInt(5);
    final p = s.pos[t][i];
    final np = p == -1 ? 0 : p + r;
    if (np == 56) sc += 100;
    if (np <= 50) {
      final a = _abs(t, np);
      if (ludoSafe.contains(a)) {
        sc += 15;
      } else {
        for (var j = 0; j < 4; j++) {
          final q = s.pos[1 - t][j];
          if (q >= 0 && q <= 50 && _abs(1 - t, q) == a) sc += 80;
        }
      }
    }
    if (p == -1) sc += 40;
    if (p >= 0) sc += p ~/ 4;
    if (sc > best) {
      best = sc;
      pick = i;
    }
  }
  return 'p$pick';
}

// ---------------- বোর্ড ----------------
Offset _pos(int p, int rel, int idx) {
  if (rel < 0) return _base[p][idx];
  if (rel <= 50) {
    final a = _abs(p, rel);
    return Offset(_ring[a][1] + 0.5, _ring[a][0] + 0.5);
  }
  if (rel <= 55) {
    final h = (p == 0 ? _h0 : _h1)[rel - 51];
    return Offset(h[1] + 0.5, h[0] + 0.5);
  }
  return Offset(p == 0 ? 6.6 : 8.4, 7.5 + (idx - 1.5) * 0.18);
}

class _PE {
  final int p, i;
  final Offset off;
  _PE(this.p, this.i, this.off);
}

List<_PE> _entries(LudoState s) {
  final raw = <_PE>[];
  for (var p = 0; p < 2; p++) {
    for (var i = 0; i < 4; i++) {
      raw.add(_PE(p, i, _pos(p, s.pos[p][i], i)));
    }
  }
  final groups = <String, List<int>>{};
  for (var k = 0; k < raw.length; k++) {
    final key = '${raw[k].off.dx.toStringAsFixed(2)}_${raw[k].off.dy.toStringAsFixed(2)}';
    groups.putIfAbsent(key, () => []).add(k);
  }
  final out = List<_PE>.from(raw);
  groups.forEach((_, ks) {
    if (ks.length > 1) {
      for (var n = 0; n < ks.length; n++) {
        final k = ks[n];
        out[k] = _PE(raw[k].p, raw[k].i,
            raw[k].off + Offset((n - (ks.length - 1) / 2) * 0.25, 0));
      }
    }
  });
  return out;
}

class _LudoPainter extends CustomPainter {
  final LudoState s;
  final int me;
  final bool enabled;
  _LudoPainter(this.s, this.me, this.enabled);

  void _star(Canvas c, Offset o) {
    final tp = TextPainter(
      text: const TextSpan(text: '★', style: TextStyle(fontSize: 0.6, color: Color(0xFFBDBDBD))),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
  }

  Path _tri(Offset a, Offset b, Offset c) => Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(b.dx, b.dy)
    ..lineTo(c.dx, c.dy)
    ..close();

  @override
  void paint(Canvas c, Size size) {
    final u = size.width / 15;
    c.scale(u, u);
    c.drawRect(const Rect.fromLTWH(0, 0, 15, 15), Paint()..color = Colors.white);

    final quad = [
      [const Rect.fromLTWH(0, 0, 6, 6), const Color(0xFFFFD0E1)],
      [const Rect.fromLTWH(9, 9, 6, 6), const Color(0xFFBBDEFB)],
      [const Rect.fromLTWH(9, 0, 6, 6), const Color(0xFFFFF3C4)],
      [const Rect.fromLTWH(0, 9, 6, 6), const Color(0xFFC8E6C9)],
    ];
    for (final q in quad) {
      c.drawRect(q[0] as Rect, Paint()..color = q[1] as Color);
      final r = q[0] as Rect;
      c.drawRRect(
          RRect.fromRectAndRadius(r.deflate(1), const Radius.circular(0.4)),
          Paint()..color = Colors.white);
    }

    final line = Paint()
      ..color = Colors.black26
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.05;
    for (var i = 0; i < 52; i++) {
      final r = _ring[i][0], col = _ring[i][1];
      Color fill = Colors.white;
      if (i == 0) fill = const Color(0xFFFFB6D0);
      if (i == 26) fill = const Color(0xFF90CAF9);
      final rect = Rect.fromLTWH(col.toDouble(), r.toDouble(), 1, 1);
      c.drawRect(rect, Paint()..color = fill);
      c.drawRect(rect, line);
      if (ludoSafe.contains(i) && i != 0 && i != 26) {
        _star(c, Offset(col + 0.5, r + 0.5));
      }
    }
    for (final h in _h0) {
      final rect = Rect.fromLTWH(h[1].toDouble(), h[0].toDouble(), 1, 1);
      c.drawRect(rect, Paint()..color = const Color(0xFFFFB6D0));
      c.drawRect(rect, line);
    }
    for (final h in _h1) {
      final rect = Rect.fromLTWH(h[1].toDouble(), h[0].toDouble(), 1, 1);
      c.drawRect(rect, Paint()..color = const Color(0xFF90CAF9));
      c.drawRect(rect, line);
    }
    // মাঝের ঘর
    c.drawPath(_tri(const Offset(6, 6), const Offset(6, 9), const Offset(7.5, 7.5)),
        Paint()..color = _pink);
    c.drawPath(_tri(const Offset(9, 6), const Offset(9, 9), const Offset(7.5, 7.5)),
        Paint()..color = _blue);
    c.drawPath(_tri(const Offset(6, 6), const Offset(9, 6), const Offset(7.5, 7.5)),
        Paint()..color = const Color(0xFFFFC107));
    c.drawPath(_tri(const Offset(6, 9), const Offset(9, 9), const Offset(7.5, 7.5)),
        Paint()..color = const Color(0xFF66BB6A));

    // গুটি
    for (final e in _entries(s)) {
      final col = e.p == 0 ? _pink : _blue;
      if (enabled && e.p == me && s.roll != null && s.legal.contains(e.i)) {
        c.drawCircle(
            e.off,
            0.5,
            Paint()
              ..color = const Color(0xFFFFC107)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.14);
      }
      c.drawCircle(e.off, 0.36, Paint()..color = col);
      c.drawCircle(
          e.off,
          0.36,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.08);
    }
  }

  @override
  bool shouldRepaint(covariant _LudoPainter old) => true;
}

class LudoView extends StatelessWidget {
  final List<String> moves;
  final int me; // 0 = প্রথম খেলোয়াড়, 1 = দ্বিতীয়
  final bool enabled;
  final void Function(String) onMove;
  const LudoView({
    super.key,
    required this.moves,
    required this.me,
    required this.enabled,
    required this.onMove,
  });

  @override
  Widget build(BuildContext context) {
    final s = ludoState(moves);
    return LayoutBuilder(builder: (ctx, box) {
      final size = min(box.maxWidth, max(120.0, box.maxHeight - 90));
      return Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: size,
          height: size,
          child: GestureDetector(
            onTapUp: (d) {
              if (!enabled || s.roll == null || s.legal.isEmpty) return;
              if (s.legal.length == 1) {
                onMove('p${s.legal.first}');
                return;
              }
              final u = size / 15;
              final pt = Offset(d.localPosition.dx / u, d.localPosition.dy / u);
              int? best;
              var bd = 1.0;
              for (final e in _entries(s)) {
                if (e.p != me || !s.legal.contains(e.i)) continue;
                final dd = (e.off - pt).distance;
                if (dd < bd) {
                  bd = dd;
                  best = e.i;
                }
              }
              if (best != null) onMove('p$best');
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CustomPaint(painter: _LudoPainter(s, me, enabled)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: s.lastBy == 0 ? _pink : _blue, width: 3),
            ),
            child: Text(s.lastRoll == 0 ? '🎲' : '${s.lastRoll}',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          if (enabled && s.roll == null)
            FilledButton.icon(
              onPressed: () => onMove('d${1 + Random().nextInt(6)}'),
              icon: const Text('🎲'),
              label: const Text('Roll'),
            )
          else if (enabled && s.roll != null)
            const Text('👆 Tap a piece', style: TextStyle(fontWeight: FontWeight.bold)),
        ]),
      ]);
    });
  }
}
