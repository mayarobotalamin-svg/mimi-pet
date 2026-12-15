import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'firebase_config.dart';
import 'main.dart';
import 'sfx.dart';
import 'typing_dots.dart';

class Msg {
  final String role;
  final String text;
  final String? photo;
  final bool err;
  Msg(this.role, this.text, {this.photo, this.err = false});
}

class MimiChatPage extends StatefulWidget {
  final Lang lang;
  const MimiChatPage({super.key, required this.lang});
  @override
  State<MimiChatPage> createState() => _MimiChatPageState();
}

class _MimiChatPageState extends State<MimiChatPage> {
  final msgs = <Msg>[];
  final ctrl = TextEditingController();
  final scroll = ScrollController();
  bool busy = false;
  Lang get l => widget.lang;

  @override
  void initState() {
    super.initState();
    final n = FirebaseAuth.instance.currentUser?.displayName ?? '';
    msgs.add(Msg(
        'assistant',
        tx(l, 'Hi $n! I\'m MIMI 🌸 Let\'s chat!', 'হাই $n! আমি MIMI 🌸 চলো গল্প করি!',
            'Hi $n! Ako si MIMI 🌸 Kwentuhan tayo!')));
  }

  void _down() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent + 200,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<String?> _loadPhoto() async {
    try {
      final s = await FirebaseFirestore.instance.collection('config').doc('mimi').get();
      final p = s.data()?['creatorPhoto'] as String?;
      return (p == null || p.isEmpty) ? null : p;
    } catch (_) {
      return null;
    }
  }

  Future<void> send() async {
    final text = ctrl.text.trim();
    if (text.isEmpty || busy) return;
    ctrl.clear();
    Sfx.play(Snd.send);
    setState(() {
      msgs.add(Msg('user', text));
      busy = true;
    });
    _down();
    try {
      final token = await FirebaseAuth.instance.currentUser!.getIdToken();
      final history = msgs
          .where((m) => !m.err)
          .map((m) => {'role': m.role, 'content': m.text})
          .toList();
      final res = await http.post(Uri.parse(workerUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'idToken': token, 'messages': history, 'lang': l.name}));
      final raw = utf8.decode(res.bodyBytes);
      Map<String, dynamic> data;
      try {
        data = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        throw 'Server replied with non-JSON (status ${res.statusCode}): '
            '${raw.length > 80 ? raw.substring(0, 80) : raw}';
      }
      if (res.statusCode != 200) throw (data['error'] ?? 'Error ${res.statusCode}');
      var reply = (data['reply'] as String?) ?? '';
      final wantPhoto = reply.contains('[[CREATOR_PHOTO]]');
      reply = reply.replaceAll('[[CREATOR_PHOTO]]', '').trim();
      String? photo;
      if (wantPhoto) photo = await _loadPhoto();
      if (!mounted) return;
      Sfx.play(Snd.receive);
      setState(() => msgs.add(Msg('assistant', reply, photo: photo)));
    } catch (e) {
      if (!mounted) return;
      setState(() => msgs.add(Msg(
          'assistant',
          tx(l, 'Oops, I couldn\'t connect 😢 ($e)', 'ইশ, কানেক্ট হতে পারছি না 😢 ($e)',
              'Naku, hindi ako makakonekta 😢 ($e)'),
          err: true)));
    }
    if (mounted) setState(() => busy = false);
    _down();
  }

  Widget bubble(Msg m) {
    final me = m.role == 'user';
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: me ? const Color(0xFFFFB6D0) : Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (m.text.isNotEmpty) Text(m.text, style: const TextStyle(fontSize: 16)),
          if (m.photo != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(base64Decode(m.photo!), width: 220, fit: BoxFit.cover),
              ),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(tx(l, 'Chat with MIMI 🌸', 'MIMI-র সাথে চ্যাট 🌸', 'Chat kay MIMI 🌸')),
          backgroundColor: Colors.transparent),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.all(12),
              children: [
                for (final m in msgs) bubble(m),
                if (busy) const Align(alignment: Alignment.centerLeft, child: TypingBubble()),
              ],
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
              IconButton.filled(onPressed: busy ? null : send, icon: const Icon(Icons.send)),
            ]),
          ),
        ]),
      ),
    );
  }
}
