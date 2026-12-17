import 'dart:math';
import 'package:flutter/material.dart';

const _lines = [
  [0, 1, 2], [3, 4, 5], [6, 7, 8],
  [0, 3, 6], [1, 4, 7], [2, 5, 8],
  [0, 4, 8], [2, 4, 6],
];

List<String> xoxBoard(List<String> moves) {
  final b = List<String>.filled(9, '');
  for (var i = 0; i < moves.length; i++) {
    final c = int.tryParse(moves[i]);
    if (c != null && c >= 0 && c < 9 && b[c] == '') b[c] = i % 2 == 0 ? 'X' : 'O';
  }
  return b;
}

List<int>? xoxLine(List<String> b) {
  for (final l in _lines) {
    if (b[l[0]] != '' && b[l[0]] == b[l[1]] && b[l[0]] == b[l[2]]) return l;
  }
  return null;
}

// 'first' = X জিতেছে, 'second' = O জিতেছে, 'draw', অথবা null
String? xoxResult(List<String> moves) {
  final b = xoxBoard(moves);
  final l = xoxLine(b);
  if (l != null) return b[l[0]] == 'X' ? 'first' : 'second';
  if (!b.contains('')) return 'draw';
  return null;
}

int _mm(List<String> b, String turn, String bot, int depth) {
  final l = xoxLine(b);
  if (l != null) return b[l[0]] == bot ? 10 - depth : depth - 10;
  if (!b.contains('')) return 0;
  var best = turn == bot ? -100 : 100;
  for (var i = 0; i < 9; i++) {
    if (b[i] != '') continue;
    b[i] = turn;
    final s = _mm(b, turn == 'X' ? 'O' : 'X', bot, depth + 1);
    b[i] = '';
    best = turn == bot ? max(best, s) : min(best, s);
  }
  return best;
}

// বট ২০% সময় ইচ্ছে করে এলোমেলো চাল দেয়, তাই হারানো যায়
String xoxBotMove(List<String> moves) {
  final b = xoxBoard(moves);
  final bot = moves.length % 2 == 0 ? 'X' : 'O';
  final empty = [for (var i = 0; i < 9; i++) if (b[i] == '') i];
  final rnd = Random();
  if (rnd.nextInt(100) < 20) return '${empty[rnd.nextInt(empty.length)]}';
  var best = -100;
  var bestMoves = <int>[];
  for (final i in empty) {
    b[i] = bot;
    final s = _mm(b, bot == 'X' ? 'O' : 'X', bot, 1);
    b[i] = '';
    if (s > best) {
      best = s;
      bestMoves = [i];
    } else if (s == best) {
      bestMoves.add(i);
    }
  }
  return '${bestMoves[rnd.nextInt(bestMoves.length)]}';
}

class XoxView extends StatelessWidget {
  final List<String> moves;
  final bool enabled;
  final void Function(String) onMove;
  const XoxView({super.key, required this.moves, required this.enabled, required this.onMove});

  @override
  Widget build(BuildContext context) {
    final b = xoxBoard(moves);
    final line = xoxLine(b) ?? const <int>[];
    return LayoutBuilder(builder: (ctx, box) {
      final size = min(min(box.maxWidth, box.maxHeight), 360.0);
      final cell = size / 3;
      return SizedBox(
        width: size,
        height: size,
        child: Column(children: [
          for (var r = 0; r < 3; r++)
            Expanded(
              child: Row(children: [
                for (var c = 0; c < 3; c++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: GestureDetector(
                        onTap: () {
                          final i = r * 3 + c;
                          if (enabled && b[i] == '') onMove('$i');
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: line.contains(r * 3 + c) ? const Color(0xFFFFF59D) : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFFD0E1), width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            b[r * 3 + c],
                            style: TextStyle(
                              fontSize: cell * 0.6,
                              fontWeight: FontWeight.bold,
                              height: 1,
                              color: b[r * 3 + c] == 'X'
                                  ? const Color(0xFFD9446F)
                                  : const Color(0xFF1E88E5),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
        ]),
      );
    });
  }
}
