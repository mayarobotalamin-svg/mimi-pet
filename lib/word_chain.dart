import 'dart:math';
import 'package:flutter/material.dart';
import 'firebase_config.dart';
import 'main.dart';

const wordMaxMoves = 40;

const _botWords =
    'apple ant arrow banana bear bird book bread butter cat candy cloud cake dog duck dance dream '
    'eagle egg elephant earth energy fish flower friend forest frog game garden goat grape green '
    'happy hat honey house heart ice island igloo jam jelly juice jungle key kite king kitchen lemon '
    'lion love lamp moon mouse music mango night nest nose nature orange owl ocean olive panda pink '
    'pizza pearl queen quiet quick rabbit rain river rose road sun star sweet smile snow tiger tree '
    'tea table turtle umbrella unit uncle violin village voice water wind window whale yellow yes '
    'year zebra zoo zero araw bahay bata kain mahal salamat tubig ibon aso pusa gabi ulan '
    'আম আকাশ মাছ ছাতা তারা রাত তালা লাল নদী দিন নাম মন নীল শিশু পাখি খাতা লতা ছবি ইট কলম জল ফুল চাঁদ সূর্য রং মা';

final List<String> botWordList = _botWords.split(' ');

bool _mark(int u) =>
    (u >= 0x0980 && u <= 0x0983) || u == 0x09BC || (u >= 0x09BE && u <= 0x09CD) || u == 0x09D7;

String lastLetter(String w) {
  var i = w.length - 1;
  while (i > 0 && _mark(w.codeUnitAt(i))) {
    i--;
  }
  return w.substring(i, i + 1).toLowerCase();
}

String firstLetter(String w) => w.substring(0, 1).toLowerCase();

List<String> wordsOf(List<String> moves) => moves.where((m) => m != 'x').toList();

// ত্রুটির কোড: short / letter / used, অথবা null (ঠিক আছে)
String? wordCheck(List<String> moves, String raw) {
  final w = raw.trim().toLowerCase();
  if (w.runes.length < 2 || w.contains(RegExp(r'\s'))) return 'short';
  final words = wordsOf(moves);
  if (words.isNotEmpty && firstLetter(w) != lastLetter(words.last)) return 'letter';
  if (words.contains(w)) return 'used';
  return null;
}

// 'x' = ওই খেলোয়াড় হার মানল
String? wordResult(List<String> moves) {
  if (moves.isNotEmpty && moves.last == 'x') {
    final loser = (moves.length - 1) % 2;
    return loser == 0 ? 'second' : 'first';
  }
  if (moves.length >= wordMaxMoves) return 'draw';
  return null;
}

String? wordBotMove(List<String> moves) {
  final words = wordsOf(moves);
  final rnd = Random();
  List<String> cands;
  if (words.isEmpty) {
    cands = botWordList.where((w) => w.codeUnitAt(0) < 0x0980).toList();
  } else {
    final need = lastLetter(words.last);
    cands = botWordList.where((w) => firstLetter(w) == need && !words.contains(w)).toList();
  }
  if (cands.isEmpty) return 'x';
  return cands[rnd.nextInt(cands.length)];
}

class WordView extends StatefulWidget {
  final List<String> moves;
  final bool enabled;
  final Lang lang;
  final void Function(String) onMove;
  const WordView({
    super.key,
    required this.moves,
    required this.enabled,
    required this.lang,
    required this.onMove,
  });
  @override
  State<WordView> createState() => _WordViewState();
}

class _WordViewState extends State<WordView> {
  final c = TextEditingController();
  String? err;
  Lang get l => widget.lang;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  String _msg(String code) {
    switch (code) {
      case 'letter':
        return tx(l, 'The word must start with the last letter.',
            'শব্দটা আগের শব্দের শেষ অক্ষর দিয়ে শুরু হতে হবে।',
            'Dapat magsimula sa huling letra.');
      case 'used':
        return tx(l, 'This word was already used.', 'এই শব্দ আগে ব্যবহার হয়েছে।',
            'Nagamit na ang salitang ito.');
      default:
        return tx(l, 'Write one word with at least 2 letters.',
            'কমপক্ষে ২ অক্ষরের একটা শব্দ লিখুন।', 'Magsulat ng isang salita na may 2 letra man lang.');
    }
  }

  void _submit() {
    final e = wordCheck(widget.moves, c.text);
    if (e != null) {
      setState(() => err = _msg(e));
      return;
    }
    final w = c.text.trim().toLowerCase();
    setState(() => err = null);
    c.clear();
    widget.onMove(w);
  }

  @override
  Widget build(BuildContext context) {
    final words = wordsOf(widget.moves);
    final last = words.isEmpty ? null : words.last;
    final need = last == null ? null : lastLetter(last);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('🔤', style: TextStyle(fontSize: 44)),
        if (last != null)
          Text(last, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
        Text(
          need == null
              ? tx(l, 'Start with any word', 'যেকোনো শব্দ দিয়ে শুরু করুন', 'Magsimula sa kahit anong salita')
              : tx(l, 'Next word starts with  "$need"', 'পরের শব্দ শুরু হবে  "$need" দিয়ে',
                  'Susunod na salita ay magsisimula sa  "$need"'),
          style: const TextStyle(fontSize: 17, color: Color(0xFFD9446F), fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: 260,
          child: TextField(
            controller: c,
            enabled: widget.enabled,
            textAlign: TextAlign.center,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
                filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
          ),
        ),
        const SizedBox(height: 8),
        Row(mainAxisSize: MainAxisSize.min, children: [
          FilledButton(
              onPressed: widget.enabled ? _submit : null,
              child: Text(tx(l, 'Send', 'পাঠান', 'Ipadala'))),
          const SizedBox(width: 10),
          OutlinedButton(
              onPressed: widget.enabled ? () => widget.onMove('x') : null,
              child: Text(tx(l, 'Give up', 'হার মানছি', 'Suko na'))),
        ]),
        if (err != null)
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(err!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final w in words.reversed.take(10))
            Chip(label: Text(w), visualDensity: VisualDensity.compact),
        ]),
      ]),
    );
  }
}
