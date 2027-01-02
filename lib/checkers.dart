import 'dart:math';
import 'package:flutter/material.dart';

// সরলীকৃত চেকার্স: বাধ্যতামূলক ক্যাচ নেই, একবারে এক ঘর টপকে খাওয়া যায়।
// বোর্ড ৬৪ ঘর, শুধু গাঢ় ঘরে গুটি থাকে। সারি ০ = উপরে (দ্বিতীয় খেলোয়াড়)।
// 1=প্রথম man, 2=প্রথম king, -1=দ্বিতীয় man, -2=দ্বিতীয় king

List<int> ckStart() {
  final b = List<int>.filled(64, 0);
  for (var sq = 0; sq < 64; sq++) {
    final r = sq ~/ 8, c = sq % 8;
    if ((r + c) % 2 == 1) {
      if (r <= 2) b[sq] = -1;
      if (r >= 5) b[sq] = 1;
    }
  }
  return b;
}

class CkMove {
  final int from, to;
  const CkMove(this.from, this.to);
  String get str => '$from-$to';
}

CkMove? _parse(String s) {
  final p = s.split('-');
  if (p.length != 2) return null;
  final f = int.tryParse(p[0]), t = int.tryParse(p[1]);
  if (f == null || t == null) return null;
  return CkMove(f, t);
}

class CkBoard {
  final List<int> b;
  final bool firstTurn;
  CkBoard(this.b, this.firstTurn);
}

void _applyOne(List<int> b, CkMove m) {
  final p = b[m.from];
  b[m.to] = p;
  b[m.from] = 0;
  final fr = m.from ~/ 8, fc = m.from % 8;
  final tr = m.to ~/ 8, tc = m.to % 8;
  if ((tr - fr).abs() == 2) {
    final mr = (fr + tr) ~/ 2, mc = (fc + tc) ~/ 2;
    b[mr * 8 + mc] = 0;
  }
  if (p == 1 && tr == 0) b[m.to] = 2;
  if (p == -1 && tr == 7) b[m.to] = -2;
}

CkBoard ckApply(List<String> moves) {
  final b = ckStart();
  var first = true;
  for (final s in moves) {
    final m = _parse(s);
    if (m == null || b[m.from] == 0) continue;
    _applyOne(b, m);
    first = !first;
  }
  return CkBoard(b, first);
}

List<CkMove> ckLegal(List<int> b, bool first) {
  final out = <CkMove>[];
  for (var sq = 0; sq < 64; sq++) {
    final p = b[sq];
    if (p == 0) continue;
    if (first && p < 0) continue;
    if (!first && p > 0) continue;
    final r = sq ~/ 8, c = sq % 8;
    final king = p.abs() == 2;
    final dirs = king
        ? const [[-1, -1], [-1, 1], [1, -1], [1, 1]]
        : (p > 0 ? const [[-1, -1], [-1, 1]] : const [[1, -1], [1, 1]]);
    for (final d in dirs) {
      final nr = r + d[0], nc = c + d[1];
      if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8 && b[nr * 8 + nc] == 0) {
        out.add(CkMove(sq, nr * 8 + nc));
      }
      final jr = r + 2 * d[0], jc = c + 2 * d[1];
      final mr = r + d[0], mc = c + d[1];
      if (jr >= 0 && jr < 8 && jc >= 0 && jc < 8 && b[jr * 8 + jc] == 0) {
        final mid = b[mr * 8 + mc];
        if (mid != 0 && (mid > 0) != (p > 0)) {
          out.add(CkMove(sq, jr * 8 + jc));
        }
      }
    }
  }
  return out;
}

String? ckResult(List<String> moves) {
  final g = ckApply(moves);
  final hasFirst = g.b.any((v) => v > 0);
  final hasSecond = g.b.any((v) => v < 0);
  if (!hasFirst) return 'second';
  if (!hasSecond) return 'first';
  final legal = ckLegal(g.b, g.firstTurn);
  if (legal.isEmpty) return g.firstTurn ? 'second' : 'first';
  if (moves.length >= 200) return 'draw';
  return null;
}

int _ckEval(List<int> b) {
  var s = 0;
  for (final v in b) {
    if (v == 1) s += 10;
    if (v == 2) s += 16;
    if (v == -1) s -= 10;
    if (v == -2) s -= 16;
  }
  return s;
}

int _ckSim(List<int> b, bool first, int depth) {
  final legal = ckLegal(b, first);
  if (legal.isEmpty) return first ? -1000 + depth : 1000 - depth;
  if (depth == 0) return _ckEval(b);
  var best = first ? -100000 : 100000;
  for (final m in legal) {
    final nb = List<int>.from(b);
    _applyOne(nb, m);
    final s = _ckSim(nb, !first, depth - 1);
    if (first) {
      if (s > best) best = s;
    } else {
      if (s < best) best = s;
    }
  }
  return best;
}

String? ckBotMove(List<String> moves) {
  final g = ckApply(moves);
  final legal = ckLegal(g.b, g.firstTurn);
  if (legal.isEmpty) return null;
  final rnd = Random();
  CkMove? best;
  var bestScore = g.firstTurn ? -1000000 : 1000000;
  for (final m in legal) {
    final nb = List<int>.from(g.b);
    _applyOne(nb, m);
    final s = _ckSim(nb, !g.firstTurn, 3) + rnd.nextInt(5);
    if ((g.firstTurn && s > bestScore) || (!g.firstTurn && s < bestScore)) {
      bestScore = s;
      best = m;
    }
  }
  return best?.str;
}

class CheckersView extends StatefulWidget {
  final List<String> moves;
  final bool iAmFirst, enabled;
  final void Function(String) onMove;
  const CheckersView({
    super.key,
    required this.moves,
    required this.iAmFirst,
    required this.enabled,
    required this.onMove,
  });
  @override
  State<CheckersView> createState() => _CheckersViewState();
}

class _CheckersViewState extends State<CheckersView> {
  int? sel;

  @override
  void didUpdateWidget(covariant CheckersView old) {
    super.didUpdateWidget(old);
    if (old.moves.length != widget.moves.length) sel = null;
  }

  @override
  Widget build(BuildContext context) {
    final g = ckApply(widget.moves);
    final legal = ckLegal(g.b, g.firstTurn);
    final targets = <int>{};
    if (sel != null) {
      for (final m in legal) {
        if (m.from == sel) targets.add(m.to);
      }
    }
    return LayoutBuilder(builder: (ctx, box) {
      final size = min(box.maxWidth, box.maxHeight);
      final cell = size / 8;
      return SizedBox(
        width: size,
        height: size,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Column(children: [
            for (var i = 0; i < 8; i++)
              Row(children: [
                for (var j = 0; j < 8; j++)
                  _cell(g.b, widget.iAmFirst ? i * 8 + j : (7 - i) * 8 + (7 - j),
                      cell, targets, legal),
              ]),
          ]),
        ),
      );
    });
  }

  Widget _cell(List<int> b, int sq, double cell, Set<int> targets, List<CkMove> legal) {
    final r = sq ~/ 8, c = sq % 8;
    final dark = (r + c) % 2 == 1;
    var bg = dark ? const Color(0xFF8D6E63) : const Color(0xFFFFE0EC);
    if (sel == sq) bg = Color.alphaBlend(const Color(0x8866BB6A), bg);
    final p = b[sq];
    return GestureDetector(
      onTap: () {
        if (!widget.enabled) return;
        if (sel != null) {
          final ok = legal.any((m) => m.from == sel && m.to == sq);
          if (ok) {
            widget.onMove('${sel!}-$sq');
            setState(() => sel = null);
            return;
          }
        }
        final mine = p != 0 && (p > 0) == widget.iAmFirst;
        setState(() => sel = mine ? sq : null);
      },
      child: Container(
        width: cell,
        height: cell,
        color: bg,
        alignment: Alignment.center,
        child: Stack(alignment: Alignment.center, children: [
          if (p != 0)
            Container(
              width: cell * 0.72,
              height: cell * 0.72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p > 0 ? const Color(0xFFD9446F) : const Color(0xFF1E88E5),
                border: Border.all(color: Colors.white, width: 2),
              ),
              alignment: Alignment.center,
              child: p.abs() == 2
                  ? const Text('♛', style: TextStyle(color: Colors.white, fontSize: 16))
                  : null,
            ),
          if (targets.contains(sq))
            Container(
              width: cell * 0.3,
              height: cell * 0.3,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x55000000)),
            ),
        ]),
      ),
    );
  }
}
