import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'firebase_config.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final prompt = TextEditingController();
  final knowledge = TextEditingController();
  final songs = TextEditingController();
  String? photo;
  bool loading = true, saving = false;

  DocumentReference<Map<String, dynamic>> get ref =>
      FirebaseFirestore.instance.collection('config').doc('mimi');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    prompt.dispose();
    knowledge.dispose();
    songs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await ref.get();
      final d = s.data() ?? {};
      final p = (d['systemPrompt'] as String?) ?? '';
      prompt.text = p.isNotEmpty ? p : defaultPrompt;
      knowledge.text = (d['knowledge'] as String?) ?? '';
      songs.text = (d['songs'] as String?) ?? '';
      final ph = (d['creatorPhoto'] as String?) ?? '';
      photo = ph.isEmpty ? null : ph;
    } catch (e) {
      prompt.text = defaultPrompt;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> pickPhoto() async {
    final x = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 700, imageQuality: 70);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    setState(() => photo = base64Encode(bytes));
  }

  bool _okLine(String l) =>
      l.trim().isNotEmpty && l.indexOf('=') > 0 && l.substring(l.indexOf('=') + 1).trim().isNotEmpty;

  int get validSongs => songs.text.split('\n').where(_okLine).length;

  int get badSongLines =>
      songs.text.split('\n').where((l) => l.trim().isNotEmpty && !_okLine(l)).length;

  bool _hasName(List<String> words) => songs.text.split('\n').any((l) {
        if (l.indexOf('=') <= 0) return false;
        final n = l.substring(0, l.indexOf('=')).toLowerCase();
        return words.any(n.contains);
      });

  bool get hasBirthday => _hasName(['birthday']);
  bool get hasNewYear => _hasName(['new year', 'newyear', 'নতুন বছর', 'নববর্ষ']);

  Future<void> save() async {
    setState(() => saving = true);
    String msg = 'Saved ✅';
    try {
      await ref.set({
        'systemPrompt': prompt.text.trim(),
        'knowledge': knowledge.text.trim(),
        'songs': songs.text.trim(),
        'creatorPhoto': photo ?? '',
      }, SetOptions(merge: true));
    } catch (e) {
      msg = '$e';
    }
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  InputDecoration _dec([String? hint]) => InputDecoration(
      hintText: hint, filled: true, fillColor: Colors.white, border: const OutlineInputBorder());

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Admin Panel 🔧'),
          backgroundColor: Colors.transparent,
          actions: [
            saving
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: SizedBox(
                        height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                : TextButton.icon(
                    onPressed: loading ? null : save,
                    icon: const Icon(Icons.save),
                    label: const Text('Save')),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: '✏️ Edit Prompt'),
              Tab(text: '🧠 Learn'),
              Tab(text: '🎵 Songs'),
            ],
          ),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: TabBarView(children: [
                  ListView(padding: const EdgeInsets.all(16), children: [
                    const Text('Creator photo', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (photo != null)
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(base64Decode(photo!), height: 180),
                        ),
                      ),
                    TextButton.icon(
                        onPressed: pickPhoto,
                        icon: const Icon(Icons.photo),
                        label: const Text('Choose / change photo')),
                    const SizedBox(height: 12),
                    const Text('System prompt', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    TextField(controller: prompt, maxLines: 14, decoration: _dec()),
                    const SizedBox(height: 12),
                    const Text('Changes apply after you press Save (top right).',
                        style: TextStyle(color: Colors.black54)),
                  ]),
                  ListView(padding: const EdgeInsets.all(16), children: [
                    const Text('Teach MIMI new things',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: knowledge,
                      maxLines: 16,
                      decoration: _dec('e.g. Fei loves pink and rainy days...'),
                    ),
                    const SizedBox(height: 12),
                    const Text('MIMI will use this information in every chat.',
                        style: TextStyle(color: Colors.black54)),
                  ]),
                  ListView(padding: const EdgeInsets.all(16), children: [
                    const Text('Songs', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    const Text(
                        'One song per line:  name = YouTube link\n'
                        'Example:  সোরা = https://youtu.be/xxxxxxxxxxx\n\n'
                        'Birthday video (plays big on 31 May):\n'
                        'birthday song = https://youtu.be/xxxxxxxxxxx\n\n'
                        'New Year video (plays big on 1 January):\n'
                        'new year song = https://youtu.be/xxxxxxxxxxx',
                        style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: songs,
                      maxLines: 14,
                      onChanged: (_) => setState(() {}),
                      decoration: _dec('new year song = https://youtu.be/xxxxxxxxxxx'),
                    ),
                    const SizedBox(height: 8),
                    Text('✅ $validSongs song(s) ready'
                        '${badSongLines > 0 ? '   ⚠️ $badSongLines line(s) missing "=" or link' : ''}'),
                    Text(hasBirthday ? '🎂 Birthday song is set' : '🎂 No birthday song yet'),
                    Text(hasNewYear ? '🎆 New Year song is set' : '🎆 No New Year song yet'),
                    const SizedBox(height: 8),
                    const Text(
                        'Then ask MIMI: "play সোরা" and she will play it inside the chat.',
                        style: TextStyle(color: Colors.black54)),
                  ]),
                ]),
              ),
      ),
    );
  }
}
