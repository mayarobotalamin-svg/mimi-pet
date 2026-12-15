import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'presence.dart';
import 'sfx.dart';

class Notify {
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  static bool humanChatOpen = false;
  static StreamSubscription? _sub;
  static String? _lastId;
  static bool _first = true;

  static void init() {
    FirebaseAuth.instance.authStateChanges().listen((u) {
      _sub?.cancel();
      _first = true;
      _lastId = null;
      final role = roleOf(u);
      if (role == null) return;
      _sub = FirebaseFirestore.instance
          .collection('chat')
          .orderBy('ts', descending: true)
          .limit(1)
          .snapshots()
          .listen((s) {
        if (s.docs.isEmpty) return;
        final d = s.docs.first;
        if (d.metadata.hasPendingWrites) return;
        if (_first) {
          _first = false;
          _lastId = d.id;
          return;
        }
        if (d.id == _lastId) return;
        _lastId = d.id;
        final m = d.data();
        if (m['from'] == role || humanChatOpen || m['unsent'] == true) return;
        _show(m);
      }, onError: (_) {});
    });
  }

  static void _show(Map<String, dynamic> m) {
    final from = '${m['from']}';
    final who = from == 'mimi' ? 'MIMI 🌸' : (from == 'admin' ? 'Al-Amin 💖' : 'Fei 💖');
    final type = m['type'] ?? 'text';
    var body = type == 'image'
        ? '📷 Photo'
        : (type == 'audio' ? '🎤 Voice message' : '${m['text'] ?? ''}');
    if (body.length > 80) body = '${body.substring(0, 80)}…';
    Sfx.play(Snd.receive);
    final st = messengerKey.currentState;
    if (st == null) return;
    st.hideCurrentSnackBar();
    st.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFFD9446F),
      duration: const Duration(seconds: 4),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(who,
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          Text(body, style: const TextStyle(color: Colors.white)),
        ],
      ),
    ));
  }
}
