import 'dart:math';
import 'package:flutter/material.dart';
import 'firebase_config.dart';
import 'game_seed.dart';
import 'main.dart';

const numMaxMoves = 14;

int numSecret() => Random(gameSeed).nextInt(100) + 1;

List<int> numBounds(List<String> moves) {
  final sec = numSecret();
  var lo = 1, hi = 100;
  for (final m in moves) {
    final g = int.tryParse(m);
    if (g == null) continue;
    if (g < sec) lo = max(lo, g + 1);
    if (g > sec) hi = min(hi, g - 1);
  }
  return [lo, hi];
}

String? numResult(List<String> moves) {
  final sec = numSecret();
  for (var i = 0; i < moves.length; i++) {
    if (int.tryParse(moves[i]) == sec) return i % 2 == 0 ? 'first' : 'second';
  }
  return moves.length >= numMaxMoves ? 'draw' : null;
}

String? numBotMove(List<String> moves) {
  final b = numBounds(moves);
  final rnd = Random();
  var lo = b[0], hi = b[1];
  if (lo > hi) {
    lo = 1;
    hi = 100;
  }
  if (rnd.nextInt(100) < 10) return '${lo + rnd.nextInt(hi - lo + 1)}';
  var g = (lo + hi) ~/ 2 + rnd.nextInt(5) - 2;
  g = g.clamp(lo, hi);
  return '$g';
}

class NumView extends StatefulWidget {
  final List<String> moves;
  final bool enabled;
  final int myIdx;
  final Lang lang;
  final void Function(String) onMove;
  const NumView({
    super.key,
    required this.moves,
    required this.enabled,
    required this.myIdx,
    required this.lang,
    required this.onMove,
  });
  @override
  State<NumView> createState() => _NumViewState();
}

class _NumViewState extends State<NumView> {
  final c = TextEditingController();
  String? err;
  Lang get l => widget.lang;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _submit() {
    final n = int.tryParse(c.text.trim());
    if (n == null || n < 1 || n > 100) {
      setState(() => err = tx(l, 'Enter a number from 1 to 100.', '১ থেকে ১০০-র মধ্যে সংখ্যা লিখুন।',
          'Maglagay ng numero mula 1 hanggang 100.'));
      return;
    }
    setState(() => err = null);
    c.clear();
    widget.onMove('$n');
  }

  @override
  Widget build(BuildContext context) {
    final sec = numSecret();
    final b = numBounds(widget.moves);
    final rows = <Widget>[];
    for (var i = widget.moves.length - 1; i >= 0 && rows.length < 6; i--) {
      final g = int.tryParse(widget.moves[i]);
      if (g == null) continue;
      final mine = i % 2 == widget.myIdx;
      final hint = g == sec ? '🎯' : (g < sec ? '⬆️' : '⬇️');
      rows.add(Text('${mine ? tx(l, 'You', 'আপনি', 'Ikaw') : '👤'}: $g  $hint',
          style: TextStyle(
              fontSize: 17, fontWeight: mine ? FontWeight.bold : FontWeight.normal)));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('🔢', style: TextStyle(fontSize: 44)),
        Text(
          tx(l, 'Guess a number between ${b[0]} and ${b[1]}',
              '${b[0]} থেকে ${b[1]}-র মধ্যে সংখ্যাটা অনুমান করুন',
              'Hulaan ang numero mula ${b[0]} hanggang ${b[1]}'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(tx(l, 'Guesses left: ${numMaxMoves - widget.moves.length}',
            'বাকি অনুমান: ${numMaxMoves - widget.moves.length}',
            'Natitirang hula: ${numMaxMoves - widget.moves.length}')),
        const SizedBox(height: 12),
        SizedBox(
          width: 220,
          child: TextField(
            controller: c,
            enabled: widget.enabled,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
                filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
            onPressed: widget.enabled ? _submit : null,
            child: Text(tx(l, 'Guess', 'অনুমান', 'Hulaan'))),
        if (err != null)
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(err!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 12),
        ...rows,
      ]),
    );
  }
}
