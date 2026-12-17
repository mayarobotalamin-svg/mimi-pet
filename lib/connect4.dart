import 'dart:math';
import 'package:flutter/material.dart';

// 0 = খালি, 1 = প্রথম খেলোয়াড়, 2 = দ্বিতীয়। ৬ সারি × ৭ কলাম, সারি ০ = উপরে
List<int> c4Board(List<String> moves) {
  final b = List<int>.filled(42, 0);
  for (var i = 0; i < moves.length; i++) {
    final c = int.tryParse(moves[i]);
    if (c == null || c < 0 || c > 6) continue;
    for (var r = 5; r >= 0; r--) {
      if (b[r * 7 + c] == 0) {
        b[r * 7 + c] = i % 2 == 0 ? 1 : 2;
        break;
      }
    }
  }
  return b;
}

List<int>? c4Line(List<int> b) {
  const dirs = [
    [0, 1],
    [1, 0],
    [1, 1],
    [1, -1]
  ];
  for (var r = 0; r < 6; r++) {
    for (var c = 0; c < 7; c++) {
      final v = b[r * 7 + c];
      if (v == 0) continue;
      for (final d in dirs) {
        final er = r + 3 * d[0], ec = c + 3 * d[1];
        if (er < 0 || er > 5 || ec < 0 || ec > 6) continue;
        var ok = true;
        for (var k = 1; k < 4; k++) {
          if (b[(r + k * d[0]) * 7 + c + k * d[1]] != v) {
            ok = false;
            break;
          }
        }
        if (ok) {
          return [for (var k = 0; k < 4; k++) (r + k * d[0]) * 7 + c + k * d[1]];
        }
      }
    }
  }
  return null;
}

String? c4Result(List<String> moves) {
  final b = c4Board(moves);
  final l = c4Line(b);
  if (l != null) return b[l[0]] == 1 ? 'first' : 'second';
  var full = true;
  for (var c = 0; c < 7; c++) {
    if (b[c] == 0) full = false;
  }
  return full ? 'draw' : null;
}

// ---------------- বট ----------------
void _drop(List<int> b, int c, int p) {
  for (var r = 5; r >= 0; r--) {
    if (b[r * 7 + c] == 0) {
      b[r * 7 + c] = p;
      return;
    }
  }
}

void _undo(List<int> b, int c) {
  for (var r = 0; r < 6; r++) {
    if (b[r * 7 + c] != 0) {
      b[r * 7 + c] = 0;
      return;
    }
  }
}

int _eval(List<int> b, int bot) {
  final opp = 3 - bot;
  var s = 0;
  for (var r = 0; r < 6; r++) {
    if (b[r * 7 + 3] == bot) s += 3;
  }
  const dirs = [
    [0, 1],
    [1, 0],
    [1, 1],
    [1, -1]
  ];
  for (var r = 0; r < 6; r++) {
    for (var c = 0; c < 7; c++) {
      for (final d in dirs) {
        final er = r + 3 * d[0], ec = c + 3 * d[1];
        if (er < 0 || er > 5 || ec < 0 || ec > 6) continue;
        var mine = 0, theirs = 0;
        for (var k = 0; k < 4; k++) {
          final v = b[(r + k * d[0]) * 7 + c + k * d[1]];
          if (v == bot) mine++;
          if (v == opp) theirs++;
        }
        if (mine > 0 && theirs > 0) continue;
        if (mine == 3) {
          s += 5;
        } else if (mine == 2) {
          s += 2;
        }
        if (theirs == 3) {
          s -= 4;
        } else if (theirs == 2) {
          s -= 1;
        }
      }
    }
  }
  return s;
}

int _mm(List<int> b, int turn, int depth, int alpha, int beta, int bot) {
  final line = c4Line(b);
  if (line != null) return b[line[0]] == bot ? 100000 + depth : -100000 - depth;
  final cols = [for (var c = 0; c < 7; c++) if (b[c] == 0) c];
  if (cols.isEmpty) return 0;
  if (depth == 0) return _eval(b, bot);
  if (turn == bot) {
    var best = -1000000;
    for (final c in [3, 2, 4, 1, 5, 0, 6]) {
      if (b[c] != 0) continue;
      _drop(b, c, turn);
      final s = _mm(b, 3 - turn, depth - 1, alpha, beta, bot);
      _undo(b, c);
      if (s > best) best = s;
      if (best > alpha) alpha = best;
      if (alpha >= beta) break;
    }
    return best;
  } else {
    var best = 1000000;
    for (final c in [3, 2, 4, 1, 5, 0, 6]) {
      if (b[c] != 0) continue;
      _drop(b, c, turn);
      final s = _mm(b, 3 - turn, depth - 1, alpha, beta, bot);
      _undo(b, c);
      if (s < best) best = s;
      if (best < beta) beta = best;
      if (alpha >= beta) break;
    }
    return best;
  }
}

// বট ১২% সময় এলোমেলো চাল দেয়, তাই হারানো যায়
String? c4BotMove(List<String> moves) {
  final b = c4Board(moves);
  final bot = moves.length % 2 == 0 ? 1 : 2;
  final cols = [3, 2, 4, 1, 5, 0, 6].where((c) => b[c] == 0).toList();
  if (cols.isEmpty) return null;
  final rnd = Random();
  if (rnd.nextInt(100) < 12) return '${cols[rnd.nextInt(cols.length)]}';
  var best = -10000000;
  var pick = cols.first;
  for (final c in cols) {
    _drop(b, c, bot);
    final s = _mm(b, 3 - bot, 3, -1000000, 1000000, bot) + rnd.nextInt(3);
    _undo(b, c);
    if (s > best) {
      best = s;
      pick = c;
    }
  }
  return '$pick';
}

// ---------------- বোর্ড ----------------
class C4View extends StatelessWidget {
  final List<String> moves;
  final bool enabled;
  final void Function(String) onMove;
  const C4View({super.key, required this.moves, required this.enabled, required this.onMove});

  @override
  Widget build(BuildContext context) {
    final b = c4Board(moves);
    final win = c4Line(b) ?? const <int>[];
    return LayoutBuilder(builder: (ctx, box) {
      final w = min(box.maxWidth, box.maxHeight * 7 / 6);
      return Container(
        width: w,
        height: w * 6 / 7,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFF3F51B5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          for (var c = 0; c < 7; c++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (enabled && b[c] == 0) onMove('$c');
                },
                child: Column(children: [
                  for (var r = 0; r < 6; r++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: b[r * 7 + c] == 0
                                ? Colors.white
                                : (b[r * 7 + c] == 1
                                    ? const Color(0xFFE53935)
                                    : const Color(0xFFFFC107)),
                            border: win.contains(r * 7 + c)
                                ? Border.all(color: Colors.white, width: 3)
                                : null,
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
        ]),
      );
    });
  }
}
