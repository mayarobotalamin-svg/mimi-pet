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

class _HumanChatPageState extends State<HumanChatPage> {
  final ctrl = TextEditingController();
  Lang get l => widget.lang;
  User get user => FirebaseAuth.instance.currentUser!;
  bool get admin => (user.email ?? '').toLowerCase() == adminEmail;

  Future<void> send() async {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    ctrl.clear();
    try {
      await FirebaseFirestore.instance.collection('chat').add({
        'text': t,
        'from': admin ? 'admin' : 'fei',
        'name': user.displayName ?? '',
        'ts': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = admin ? 'admin' : 'fei';
    final title = admin ? 'Fei 💖' : 'Al-Amin 💖';
    return Scaffold(
      appBar: AppBar(title: Text(title), backgroundColor: Colors.transparent),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('chat')
                  .orderBy('ts', descending: true)
                  .limit(100)
                  .snapshots(),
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
                    final d = docs[i].data();
                    final mine = d['from'] == me;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        constraints:
                            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                        decoration: BoxDecoration(
                          color: mine ? const Color(0xFFFFB6D0) : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text('${d['text'] ?? ''}', style: const TextStyle(fontSize: 16)),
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
