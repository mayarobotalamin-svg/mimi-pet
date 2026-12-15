import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'firebase_config.dart';
import 'main.dart';

class HumanChatPage extends StatefulWidget {
  final Lang lang;
  const HumanChatPage({super.key, required this.lang});
  @override
  State<HumanChatPage> createState() => _HumanChatPageState();
}

class _HumanChatPageState extends State<HumanChatPage> with WidgetsBindingObserver {
  final ctrl = TextEditingController();
  final db = FirebaseFirestore.instance;
  Lang get l => widget.lang;
  User get user => FirebaseAuth.instance.currentUser!;
  bool get admin => (user.email ?? '').toLowerCase() == adminEmail;
  String get me => admin ? 'admin' : 'fei';
  String get other => admin ? 'fei' : 'admin';
  String get otherName => admin ? 'Fei 💖' : 'Al-Amin 💖';

  bool fg = true;
  Timer? clock, typingStop;
  DateTime? lastTypingWrite;
  QuerySnapshot<Map<String, dynamic>>? lastUnseen;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? unseenSub;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> chatStream;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> presenceStream;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    chatStream = db
        .collection('chat')
        .orderBy('ts', descending: true)
        .limit(100)
        .snapshots(includeMetadataChanges: true);
    presenceStream = db.collection('presence').doc(other).snapshots();
    clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
    unseenSub = db
        .collection('chat')
        .where('from', isEqualTo: other)
        .where('seen', isEqualTo: false)
        .snapshots()
        .listen((s) {
      lastUnseen = s;
      _markSeen();
    }, onError: (_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock?.cancel();
    typingStop?.cancel();
    unseenSub?.cancel();
    _setTyping(false);
    ctrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    fg = state == AppLifecycleState.resumed;
    if (fg) _markSeen();
  }

  void _markSeen() {
    final s = lastUnseen;
    if (s == null || !fg) return;
    for (final d in s.docs) {
      d.reference.update({
        'seen': true,
        'delivered': true,
        'seenAt': FieldValue.serverTimestamp(),
      }).catchError((_) {});
    }
  }

  Future<void> _setTyping(bool t) async {
    try {
      await db.collection('presence').doc(me).set(
        {'typingAt': t ? FieldValue.serverTimestamp() : null},
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  void _onTyping(String v) {
    if (v.trim().isEmpty) {
      typingStop?.cancel();
      lastTypingWrite = null;
      _setTyping(false);
      return;
    }
    final now = DateTime.now();
    if (lastTypingWrite == null || now.difference(lastTypingWrite!).inSeconds >= 2) {
      lastTypingWrite = now;
      _setTyping(true);
    }
    typingStop?.cancel();
    typingStop = Timer(const Duration(seconds: 3), () {
      lastTypingWrite = null;
      _setTyping(false);
    });
  }

  Future<void> send() async {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    ctrl.clear();
    typingStop?.cancel();
    lastTypingWrite = null;
    _setTyping(false);
    try {
      await db.collection('chat').add({
        'text': t,
        'from': me,
        'name': user.displayName ?? '',
        'ts': FieldValue.serverTimestamp(),
        'delivered': false,
        'seen': false,
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  String fmtTime(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.hour >= 12 ? 'PM' : 'AM'}';
  }

  bool isOnline(Map<String, dynamic>? d) {
    if (d == null) return false;
    final ls = (d['lastSeen'] as Timestamp?)?.toDate();
    return d['online'] == true && ls != null && DateTime.now().difference(ls).inSeconds < 60;
  }

  bool isTyping(Map<String, dynamic>? d) {
    if (d == null || !isOnline(d)) return false;
    final ta = (d['typingAt'] as Timestamp?)?.toDate();
    return ta != null && DateTime.now().difference(ta).inSeconds < 6;
  }

  String statusText(Map<String, dynamic>? d) {
    if (d == null) return '';
    if (isTyping(d)) return tx(l, 'typing...', 'লিখছে...', 'nagta-type...');
    if (isOnline(d)) return tx(l, 'online', 'অনলাইন', 'online');
    final ls = (d['lastSeen'] as Timestamp?)?.toDate();
    if (ls == null) return tx(l, 'offline', 'অফলাইন', 'offline');
    final now = DateTime.now();
    final diff = DateTime(now.year, now.month, now.day)
        .difference(DateTime(ls.year, ls.month, ls.day))
        .inDays;
    final time = fmtTime(ls);
    if (diff == 0) {
      return tx(l, 'last seen today at $time', 'শেষ দেখা আজ $time', 'huling nakita ngayon, $time');
    }
    if (diff == 1) {
      return tx(l, 'last seen yesterday at $time', 'শেষ দেখা গতকাল $time',
          'huling nakita kahapon, $time');
    }
    final date = '${ls.day}/${ls.month}/${ls.year}';
    return tx(l, 'last seen $date', 'শেষ দেখা $date', 'huling nakita $date');
  }

  Widget ticks(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    if (d.metadata.hasPendingWrites) {
      return const Icon(Icons.access_time, size: 14, color: Colors.black45);
    }
    if (data['seen'] == true) {
      return const Icon(Icons.done_all, size: 16, color: Color(0xFF1E88E5));
    }
    if (data['delivered'] == true) {
      return const Icon(Icons.done_all, size: 16, color: Colors.black45);
    }
    return const Icon(Icons.done, size: 16, color: Colors.black45);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: presenceStream,
          builder: (_, s) {
            final d = s.data?.data();
            final on = isOnline(d);
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(otherName, style: const TextStyle(fontSize: 18)),
              Text(statusText(d),
                  style: TextStyle(
                      fontSize: 12,
                      color: on ? Colors.green.shade700 : Colors.black54,
                      fontWeight: FontWeight.normal)),
            ]);
          },
        ),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: chatStream,
              builder: (ctx, snap) {
                if (snap.hasError) return Center(child: Text('${snap.error}'));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return Center(
                      child: Text(tx(l, 'Say hi 👋', 'একটা হাই বলুন 👋', 'Mag-hi ka 👋')));
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (_, i) {
                    final doc = docs[i];
                    final d = doc.data();
                    final mine = d['from'] == me;
                    final ts = (d['ts'] as Timestamp?)?.toDate() ?? DateTime.now();
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
                        constraints:
                            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                        decoration: BoxDecoration(
                          color: mine ? const Color(0xFFFFB6D0) : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text('${d['text'] ?? ''}',
                                  style: const TextStyle(fontSize: 16)),
                            ),
                            const SizedBox(height: 2),
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              Text(fmtTime(ts),
                                  style: const TextStyle(fontSize: 11, color: Colors.black54)),
                              if (mine) ...[const SizedBox(width: 4), ticks(doc)],
                            ]),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: ctrl,
                  onChanged: _onTyping,
                  onSubmitted: (_) => send(),
                  decoration: InputDecoration(
                    hintText: tx(l, 'Type a message...', 'মেসেজ লিখুন...', 'Mag-type ng mensahe...'),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: send, icon: const Icon(Icons.send)),
            ]),
          ),
        ]),
      ),
    );
  }
}
