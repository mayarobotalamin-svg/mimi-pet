import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'call_service.dart';
import 'firebase_config.dart';
import 'game_hub.dart';
import 'notify.dart';
import 'presence.dart';

class Push {
  static bool _started = false;
  static StreamSubscription? _chat, _call, _game, _refresh;
  static String? _chatLast;
  static bool _chatFirst = true;
  static int _callLast = 0, _gameLast = 0;
  static bool _warned = false;

  static void init() {
    if (_started) return;
    _started = true;
    FirebaseAuth.instance.authStateChanges().listen(_onAuth);
    FirebaseMessaging.onMessageOpenedApp.listen(_opened);
    FirebaseMessaging.instance.getInitialMessage().then((m) {
      if (m != null) Future.delayed(const Duration(seconds: 3), () => _opened(m));
    }).catchError((_) {});
  }

  static Future<void> _onAuth(User? u) async {
    await _chat?.cancel();
    await _call?.cancel();
    await _game?.cancel();
    await _refresh?.cancel();
    _chatFirst = true;
    _chatLast = null;
    final role = roleOf(u);
    if (role == null) return;

    // নোটিফিকেশনের অনুমতি ও ফোনের টোকেন সেভ
    try {
      await FirebaseMessaging.instance.requestPermission();
      final t = await FirebaseMessaging.instance.getToken();
      if (t != null) await _saveToken(role, t);
      _refresh = FirebaseMessaging.instance.onTokenRefresh.listen((nt) => _saveToken(role, nt));
    } catch (_) {}

    final db = FirebaseFirestore.instance;

    // আমি মেসেজ পাঠালে অপরজনকে পুশ
    _chat = db
        .collection('chat')
        .orderBy('ts', descending: true)
        .limit(1)
        .snapshots()
        .listen((s) {
      if (s.docs.isEmpty) return;
      final d = s.docs.first;
      if (d.metadata.hasPendingWrites) return;
      if (_chatFirst) {
        _chatFirst = false;
        _chatLast = d.id;
        return;
      }
      if (d.id == _chatLast) return;
      _chatLast = d.id;
      if (d.data()['from'] == role) _send('msg', '');
    }, onError: (_) {});

    // আমি কল দিলে অপরজনকে পুশ
    _call = db.collection('calls').doc('main').snapshots().listen((s) {
      final d = s.data();
      if (d == null || s.metadata.hasPendingWrites) return;
      if (d['state'] != 'ringing' || d['from'] != role) return;
      final ts = (d['ts'] as Timestamp?)?.toDate();
      if (ts == null) return;
      final ms = ts.millisecondsSinceEpoch;
      if (ms == _callLast) return;
      _callLast = ms;
      if (DateTime.now().difference(ts).inSeconds > 20) return;
      _send('call', '${d['type']}');
    }, onError: (_) {});

    // আমি গেমের আমন্ত্রণ পাঠালে অপরজনকে পুশ
    _game = db.collection('games').doc('main').snapshots().listen((s) {
      final d = s.data();
      if (d == null || s.metadata.hasPendingWrites) return;
      if (d['status'] != 'invite' || d['host'] != role) return;
      final ts = (d['ts'] as Timestamp?)?.toDate();
      if (ts == null) return;
      final ms = ts.millisecondsSinceEpoch;
      if (ms == _gameLast) return;
      _gameLast = ms;
      if (DateTime.now().difference(ts).inSeconds > 20) return;
      _send('game', '${d['type']}');
    }, onError: (_) {});
  }

  static Future<void> _saveToken(String role, String token) async {
    try {
      await FirebaseFirestore.instance
          .collection('tokens')
          .doc(role)
          .set({'token': token, 'ts': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  // লগআউটের আগে এই ফোনের টোকেন মুছে ফেলা (অন্য ফোনের টোকেন নয়)
  static Future<void> clearToken() async {
    try {
      final role = roleOf(FirebaseAuth.instance.currentUser);
      if (role == null) return;
      final mine = await FirebaseMessaging.instance.getToken();
      final ref = FirebaseFirestore.instance.collection('tokens').doc(role);
      final s = await ref.get();
      if (s.data()?['token'] == mine) await ref.delete();
    } catch (_) {}
  }

  static Future<void> _send(String kind, String sub) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final token = await user.getIdToken();
      final res = await http.post(Uri.parse(workerUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'idToken': token, 'mode': 'push', 'kind': kind, 'sub': sub}));
      if (res.statusCode != 200 && !_warned && roleOf(user) == 'admin') {
        _warned = true;
        final raw = utf8.decode(res.bodyBytes);
        Notify.messengerKey.currentState?.showSnackBar(SnackBar(
          duration: const Duration(seconds: 8),
          content: Text('Push failed (${res.statusCode}): ${raw.length > 160 ? raw.substring(0, 160) : raw}'),
        ));
      }
    } catch (_) {}
  }

  // নোটিফিকেশনে ট্যাপ করলে কল/গেমের পাতা খোলা
  static Future<void> _opened(RemoteMessage m) async {
    final role = roleOf(FirebaseAuth.instance.currentUser);
    if (role == null) return;
    final nav = callNavKey.currentState;
    if (nav == null) return;
    final type = m.data['type'];
    try {
      if (type == 'call') {
        if (CallService.busy) return;
        final s = await FirebaseFirestore.instance.collection('calls').doc('main').get();
        final d = s.data();
        if (d == null || d['state'] != 'ringing' || d['from'] == role) return;
        final ts = (d['ts'] as Timestamp?)?.toDate();
        if (ts == null || DateTime.now().difference(ts).inSeconds > 60) return;
        CallService.busy = true;
        nav
            .push(MaterialPageRoute(
                builder: (_) => IncomingCallPage(
                    role: role, type: '${d['type']}', from: '${d['from']}')))
            .whenComplete(() => CallService.busy = false);
      } else if (type == 'game') {
        if (GameService.busy) return;
        final s = await FirebaseFirestore.instance.collection('games').doc('main').get();
        final d = s.data();
        if (d == null || d['status'] != 'invite' || d['host'] == role) return;
        final ts = (d['ts'] as Timestamp?)?.toDate();
        if (ts == null || DateTime.now().difference(ts).inSeconds > 90) return;
        final lang = await savedLang();
        GameService.busy = true;
        nav
            .push(MaterialPageRoute(
                builder: (_) => GameInvitePage(
                    lang: lang, type: '${d['type']}', from: '${d['host']}')))
            .whenComplete(() => GameService.busy = false);
      }
    } catch (_) {}
  }
}
