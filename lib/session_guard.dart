import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'notify.dart';
import 'presence.dart';

class SessionGuard {
  static StreamSubscription? _sub;
  static String? _sid;
  static bool _started = false;

  static void init() {
    if (_started) return;
    _started = true;
    FirebaseAuth.instance.authStateChanges().listen(_onAuth);
  }

  static String _newSid() =>
      '${DateTime.now().millisecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';

  static Future<void> _onAuth(User? u) async {
    await _sub?.cancel();
    _sub = null;
    final prefs = await SharedPreferences.getInstance();
    final role = roleOf(u);

    if (u == null || role == null) {
      _sid = null;
      for (final k in prefs.getKeys().where((k) => k.startsWith('sid_')).toList()) {
        await prefs.remove(k);
      }
      return;
    }

    final key = 'sid_${u.uid}';
    var sid = prefs.getString(key);
    final ref = FirebaseFirestore.instance.collection('sessions').doc(role);

    // নতুন লগইন: এই ডিভাইস নিজেকে "বর্তমান ডিভাইস" ঘোষণা করে
    if (sid == null) {
      sid = _newSid();
      await prefs.setString(key, sid);
      ref.set({'sid': sid, 'ts': FieldValue.serverTimestamp()}).catchError((_) {});
    }
    _sid = sid;

    _sub = ref.snapshots(includeMetadataChanges: true).listen((s) {
      if (s.metadata.hasPendingWrites || s.metadata.isFromCache) return;
      final d = s.data();
      if (d == null) return;
      final remote = d['sid'];
      if (remote is String && remote != _sid) _kick();
    }, onError: (_) {});
  }

  static Future<void> _kick() async {
    _sid = null;
    await _sub?.cancel();
    _sub = null;
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    final st = Notify.messengerKey.currentState;
    st?.showSnackBar(const SnackBar(
      duration: Duration(seconds: 6),
      content: Text(
          'Logged out: this account was signed in on another device.\n'
          'এই অ্যাকাউন্ট অন্য ডিভাইসে লগইন হয়েছে, তাই লগআউট করা হলো।'),
    ));
  }
}
