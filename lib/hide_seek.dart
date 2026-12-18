import 'dart:math';
import 'package:flutter/material.dart';
import 'firebase_config.dart';
import 'main.dart';

const hideSpots = ['🌳', '🛋️', '🪴', '🚪', '📦', '🛏️'];
const hideTries = 3;

// চাল ০ = লুকানোর জায়গা (খেলোয়াড় ০), তারপর সিকারের (খেলোয়াড় ১) অনুমান
String? hideResult(List<String> moves) {
  if (moves.length < 2) return null;
  final guesses = moves.sublist(1);
  if (guesses.contains(moves[0])) return 'second';
  if (guesses.length >= hideTries) return 'first';
  return null;
}

int hideTurn(List<String> moves) => moves.isEmpty ? 0 : 1;

String? hideBotMove(List<String> moves) {
  final rnd = Random();
  if (moves.isEmpty) return '${rnd.nextInt(hideSpots.length)}';
  final tried = moves.sublist(1);
  final free = [
    for (var i = 0; i < hideSpots.length; i++) if (!tried.contains('$i')) i
  ];
  if (free.isEmpty) return null;
  return '${free[rnd.nextInt(free.length)]}';
}

class HideView extends StatelessWidget {
  final List<String> moves;
  final int me;
  final bool enabled;
  final Lang lang;
  final void Function(String) onMove;
  const HideView({
    super.key,
    required this.moves,
    required this.me,
    required this.enabled,
    required this.lang,
    required this.onMove,
  });

  Lang get l => lang;

  @override
  Widget build(BuildContext context) {
    final hider = me == 0;
    final res = hideResult(moves);
    final hidden = moves.isEmpty ? null : moves[0];
    final guesses = moves.length > 1 ? moves.sublist(1) : <String>[];

    String msg;
    if (moves.isEmpty) {
      msg = hider
          ? tx(l, 'MIMI closed her eyes 🙈 Pick a hiding spot!',
              'MIMI চোখ বন্ধ করেছে 🙈 লুকানোর জায়গা বেছে নিন!',
              'Pumikit si MIMI 🙈 Pumili ng taguan!')
          : tx(l, 'MIMI says: close your eyes! 🙈', 'MIMI বলছে: চোখটা বন্ধ করো তো! 🙈',
              'Sabi ni MIMI: ipikit mo ang mga mata mo! 🙈');
    } else if (res == 'first') {
      msg = tx(l, 'Not found! 😹', 'খুঁজে পায়নি! 😹', 'Hindi nahanap! 😹');
    } else if (res == 'second') {
      msg = tx(l, 'Found! 😺', 'পেয়ে গেছে! 😺', 'Nahanap! 😺');
    } else if (hider) {
      msg = tx(l, 'Hiding... shhh 🤫', 'লুকিয়ে আছি... শশশ 🤫', 'Nagtatago... shhh 🤫');
    } else {
      msg = tx(l, 'Open your eyes and find me! Tries left: ${hideTries - guesses.length}',
          'চোখ খোলো আর আমাকে খোঁজো! বাকি চেষ্টা: ${hideTries - guesses.length}',
          'Dumilat ka at hanapin ako! Natitirang subok: ${hideTries - guesses.length}');
    }

    // সিকার জানে না কে কোথায়, তাই চোখ বন্ধ থাকার সময় জায়গাগুলো দেখায় না
    final showSpots = moves.isNotEmpty || hider;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(moves.isEmpty && !hider ? '🙈' : '🫣', style: const TextStyle(fontSize: 56)),
        const SizedBox(height: 8),
        Text(msg,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        if (showSpots)
          Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
            for (var i = 0; i < hideSpots.length; i++) _spot(i, hider, hidden, guesses, res),
          ]),
      ]),
    );
  }

  Widget _spot(int i, bool hider, String? hidden, List<String> guesses, String? res) {
    final tried = guesses.contains('$i');
    final isHidden = hidden == '$i';
    String face = hideSpots[i];
    if (tried) face = isHidden ? '😺' : '❌';
    if (res == 'first' && isHidden) face = '😺';
    final mine = hider && isHidden;
    return GestureDetector(
      onTap: () {
        if (!enabled || tried) return;
        if (moves.isEmpty && hider) onMove('$i');
        if (moves.isNotEmpty && !hider) onMove('$i');
      },
      child: Container(
        width: 86,
        height: 86,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: mine ? const Color(0xFFD9446F) : const Color(0xFFFFD0E1), width: mine ? 4 : 2),
        ),
        child: Text(face, style: const TextStyle(fontSize: 40, height: 1)),
      ),
    );
  }
}
