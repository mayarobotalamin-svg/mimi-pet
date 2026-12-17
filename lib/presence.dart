import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'firebase_config.dart';
import 'game_hub.dart';

String? roleOf(User? u) {
  final e = (u?.email ?? '').toLowerCase();
  if (e == adminEmail) return 'admin';
  if (e == feiEmail) return 'fei';
  return null;
}

class Presence with WidgetsBindingObserver {
  Presence._();
  static final Presence _i = Presence._();
  static void init() => _i._init();

  bool _started = false;
  bool _fg = true;
  Timer? _beat;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _deliverSub;

  void _init() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    FirebaseAuth.instance.authStateChanges().listen(_onAuth);
    GameService.init();
  }

  void _onAuth(User? u) {
    _beat?.cancel();
    _deliverSub?.cancel();
    final role = roleOf(u);
    if (role == null) return;
    _write(true);
    _beat = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_fg) _write(true);
    });
    final other = role == 'admin' ? 'fei' : 'admin';
    _deliverSub = FirebaseFirestore.instance
        .collection('chat')
        .where('from', isEqualTo: other)
        .where('delivered', isEqualTo: false)
        .snapshots()
        .listen((s) {
      for (final d in s.docs) {
        d.reference.update({'delivered': true}).catchError((_) {});
      }
    }, onError: (_) {});
  }

  Future<void> _write(bool online) async {
    final role = roleOf(FirebaseAuth.instance.currentUser);
    if (role == null) return;
    try {
      await FirebaseFirestore.instance.collection('presence').doc(role).set(
        {'online': online, 'lastSeen': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _fg = state == AppLifecycleState.resumed;
    _write(_fg);
  }
}
