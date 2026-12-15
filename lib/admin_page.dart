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
  String? photo;
  bool loading = true, saving = false;

  DocumentReference<Map<String, dynamic>> get ref =>
      FirebaseFirestore.instance.collection('config').doc('mimi');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await ref.get();
      final d = s.data() ?? {};
      final p = (d['systemPrompt'] as String?) ?? '';
      prompt.text = p.isNotEmpty ? p : defaultPrompt;
      knowledge.text = (d['knowledge'] as String?) ?? '';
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

  Future<void> save() async {
    setState(() => saving = true);
    String msg = 'Saved ✅';
    try {
      await ref.set({
        'systemPrompt': prompt.text.trim(),
        'knowledge': knowledge.text.trim(),
        'creatorPhoto': photo ?? '',
      }, SetOptions(merge: true));
    } catch (e) {
      msg = '$e';
    }
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Panel 🔧'), backgroundColor: Colors.transparent),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(padding: const EdgeInsets.all(16), children: [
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
                TextField(
                  controller: prompt,
                  maxLines: 12,
                  decoration: const InputDecoration(
                      filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
                ),
                const SizedBox(height: 16),
                const Text('New info / training for MIMI',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: knowledge,
                  maxLines: 8,
                  decoration: const InputDecoration(
                      hintText: 'e.g. Fei loves pink and rainy days...',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: saving ? null : save,
                    child: saving
                        ? const SizedBox(
                            height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Save')),
              ]),
            ),
    );
  }
}
