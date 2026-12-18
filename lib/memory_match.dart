import 'dart:math';
import 'package:flutter/material.dart';
import 'game_seed.dart';

const _faces = ['🍓', '🍎', '🌸', '🐱', '🐶', '⭐', '🎈', '🍩'];

List<int> _layout() {
  final l = [for (var i = 0; i < 16; i++) i % 8];
  l.shuffle(Random(gameSeed));
  return l;
}

class MemState {
  final List<int> layout = _layout();
  final List<int> owner = List<int>.filled(16, 0);
  List<int> attempt = [];
  List<int> open = [];
  final Set<int> seen = {};
  int turn = 0, s1 = 0, s2 = 0;
}

MemState memState(List<String> moves) {
  final s = MemState();
  for (final m in moves) {
    final i = int.tryParse(m);
    if (i == null || i < 0 || i > 15 || s.owner[i] != 0 || s.attempt.contains(i)) continue;
    if (s.attempt.isEmpty) s.open = [];
    s.seen.add(i);
    s.attempt.add(i);
    if (s.attempt.length == 2) {
      final a = s.attempt[0], b = s.attempt[1];
      if (s.layout[a] == s.layout[b]) {
        s.owner[a] = s.turn + 1;
        s.owner[b] = s.turn + 1;
        if (s.turn == 0) {
          s.s1++;
        } else {
          s.s2++;
        }
      } else {
        s.open = [a, b];
        s.turn = 1 - s.turn;
      }
      s.attempt = [];
    }
  }
  return s;
}

String? memResult(List<String> moves) {
  final s = memState(moves);
  if (s.s1 + s.s2 < 8) return null;
  if (s.s1 > s.s2) return 'first';
  if (s.s2 > s.s1) return 'second';
  return 'draw';
}

int memTurn(List<String> moves) => memState(moves).turn;

// বট: দেখা কার্ডের ৭০% মনে রাখে
String? memBotMove(List<String> moves) {
  final s = memState(moves);
  final rnd = Random();
  final free = [
    for (var i = 0; i < 16; i++) if (s.owner[i] == 0 && !s.attempt.contains(i)) i
  ];
  if (free.isEmpty) return null;
  final known = s.seen.where((i) => s.owner[i] == 0 && rnd.nextInt(100) < 70).toSet();
  final unseen = free.where((i) => !s.seen.contains(i)).toList();
  final pool = unseen.isNotEmpty ? unseen : free;
  if (s.attempt.isEmpty) {
    final byFace = <int, List<int>>{};
    for (final i in known) {
      byFace.putIfAbsent(s.layout[i], () => []).add(i);
    }
    for (final e in byFace.values) {
      if (e.length >= 2) return '${e.first}';
    }
    return '${pool[rnd.nextInt(pool.length)]}';
  }
  final f = s.attempt[0];
  for (final i in known) {
    if (i != f && s.layout[i] == s.layout[f]) return '$i';
  }
  return '${pool[rnd.nextInt(pool.length)]}';
}

class MemView extends StatelessWidget {
  final List<String> moves;
  final bool enabled;
  final void Function(String) onMove;
  const MemView({super.key, required this.moves, required this.enabled, required this.onMove});

  @override
  Widget build(BuildContext context) {
    final s = memState(moves);
    return LayoutBuilder(builder: (ctx, box) {
      final size = min(box.maxWidth, max(120.0, box.maxHeight - 40));
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Text('🔴 ${s.s1}   –   ${s.s2} 🔵',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        SizedBox(
          width: size,
          height: size,
          child: Column(children: [
            for (var r = 0; r < 4; r++)
              Expanded(
                child: Row(children: [
                  for (var c = 0; c < 4; c++) Expanded(child: _card(s, r * 4 + c)),
                ]),
              ),
          ]),
        ),
      ]);
    });
  }

  Widget _card(MemState s, int i) {
    final up = s.owner[i] != 0 || s.attempt.contains(i) || s.open.contains(i);
    Color bg = const Color(0xFFFF8FB8);
    if (up) {
      bg = s.owner[i] == 1
          ? const Color(0xFFFFD0E1)
          : (s.owner[i] == 2 ? const Color(0xFFBBDEFB) : Colors.white);
    }
    return Padding(
      padding: const EdgeInsets.all(3),
      child: GestureDetector(
        onTap: () {
          if (enabled && s.owner[i] == 0 && !s.attempt.contains(i)) onMove('$i');
        },
        child: Container(
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
          alignment: Alignment.center,
          child: Text(up ? _faces[s.layout[i]] : '❔',
              style: const TextStyle(fontSize: 30, height: 1)),
        ),
      ),
    );
  }
}
