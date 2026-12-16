import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'firebase_config.dart';
import 'main.dart';
import 'media_widgets.dart';
import 'rich_text.dart';
import 'sfx.dart';
import 'typing_dots.dart';

class Msg {
  final String role;
  final String text;
  final bool photo;
  final bool err;
  Msg(this.role, this.text, {this.photo = false, this.err = false});
  Map<String, dynamic> toJson() => {'r': role, 't': text, 'p': photo};
  static Msg fromJson(Map<String, dynamic> j) =>
      Msg('${j['r']}', '${j['t']}', photo: j['p'] == true);
}

class Conv {
  String id;
  String title;
  int updated;
  List<Msg> msgs;
  Conv(this.id, this.title, this.updated, this.msgs);
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'u': updated,
        'm': msgs.where((m) => !m.err).map((m) => m.toJson()).toList(),
      };
  static Conv fromJson(Map<String, dynamic> j) => Conv(
        '${j['id']}',
        '${j['title']}',
        (j['u'] as num?)?.toInt() ?? 0,
        ((j['m'] as List?) ?? [])
            .map((e) => Msg.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class Song {
  final String name, url;
  Song(this.name, this.url);
}

List<Song> parseSongs(String raw) {
  final out = <Song>[];
  for (final line in raw.split('\n')) {
    final i = line.indexOf('=');
    if (i <= 0) continue;
    final name = line.substring(0, i).trim();
    final url = line.substring(i + 1).trim();
    if (name.isNotEmpty && url.isNotEmpty) out.add(Song(name, url));
  }
  return out;
}

String? youtubeId(String url) {
  final u = url.trim();
  if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(u)) return u;
  final patterns = [
    RegExp(r'youtu\.be/([A-Za-z0-9_-]{11})'),
    RegExp(r'[?&]v=([A-Za-z0-9_-]{11})'),
    RegExp(r'youtube\.com/(?:shorts|embed|live)/([A-Za-z0-9_-]{11})'),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(u);
    if (m != null) return m.group(1);
  }
  return null;
}

class MimiChatPage extends StatefulWidget {
  final Lang lang;
  const MimiChatPage({super.key, required this.lang});
  @override
  State<MimiChatPage> createState() => _MimiChatPageState();
}

class _MimiChatPageState extends State<MimiChatPage> {
  final ctrl = TextEditingController();
  final scroll = ScrollController();
  final List<Conv> convs = [];
  late Conv current;
  String? busyId;
  SharedPreferences? prefs;
  Uint8List? photoBytes;
  bool photoTried = false;
  int _exchanges = 0;
  YoutubePlayerController? yt;
  String? nowPlaying;
  Lang get l => widget.lang;

  String get _key => 'mimi_hist_${FirebaseAuth.instance.currentUser?.uid ?? 'x'}';

  Msg _greeting() {
    final n = FirebaseAuth.instance.currentUser?.displayName ?? '';
    return Msg(
        'assistant',
        tx(l, 'Hi $n! I\'m MIMI 🌸 Let\'s chat!', 'হাই $n! আমি MIMI 🌸 চলো গল্প করি!',
            'Hi $n! Ako si MIMI 🌸 Kwentuhan tayo!'));
  }

  Conv _newConv() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return Conv('$now', '', now, [_greeting()]);
  }

  @override
  void initState() {
    super.initState();
    current = _newConv();
    _load();
  }

  @override
  void dispose() {
    yt?.close();
    ctrl.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    prefs = p;
    final raw = p.getString(_key);
    if (raw == null) return;
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) => Conv.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      for (final c in list) {
        if (!convs.any((x) => x.id == c.id)) convs.add(c);
      }
      convs.sort((a, b) => b.updated.compareTo(a.updated));
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _persist() async {
    convs.sort((a, b) => b.updated.compareTo(a.updated));
    while (convs.length > 50) {
      convs.removeLast();
    }
    final p = prefs ??= await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(convs.map((c) => c.toJson()).toList()));
  }

  void _down() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent + 200,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _ensurePhoto() async {
    if (photoBytes != null || photoTried) return;
    photoTried = true;
    try {
      final s = await FirebaseFirestore.instance.collection('config').doc('mimi').get();
      final p = s.data()?['creatorPhoto'] as String?;
      if (p != null && p.isNotEmpty) photoBytes = base64Decode(p);
    } catch (_) {}
    if (mounted) setState(() {});
  }

  // ---------- গান ----------
  Future<String?> _playSong(String wanted) async {
    try {
      final s = await FirebaseFirestore.instance.collection('config').doc('mimi').get();
      final songs = parseSongs((s.data()?['songs'] as String?) ?? '');
      final w = wanted.trim().toLowerCase();
      Song? hit;
      for (final x in songs) {
        if (x.name.toLowerCase() == w) hit = x;
      }
      hit ??= songs.cast<Song?>().firstWhere(
          (x) => x!.name.toLowerCase().contains(w) || w.contains(x.name.toLowerCase()),
          orElse: () => null);
      if (hit == null) return null;
      final id = youtubeId(hit.url);
      if (id == null) return null;
      yt?.close();
      yt = YoutubePlayerController.fromVideoId(
        videoId: id,
        autoPlay: true,
        params: const YoutubePlayerParams(
          showControls: true,
          showFullscreenButton: false,
          mute: false,
          origin: 'https://www.youtube-nocookie.com',
        ),
      );
      nowPlaying = hit.name;
      if (mounted) setState(() {});
      return hit.name;
    } catch (_) {
      return null;
    }
  }

  void _stopSong() {
    yt?.close();
    setState(() {
      yt = null;
      nowPlaying = null;
    });
  }

  Widget miniPlayer() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      decoration: BoxDecoration(
          color: Colors.black, borderRadius: BorderRadius.circular(14)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
          child: Row(children: [
            const Text('🎵 ', style: TextStyle(fontSize: 14)),
            Expanded(
              child: Text(nowPlaying ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13)),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, color: Colors.white, size: 18),
              onPressed: _stopSong,
            ),
          ]),
        ),
        ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
          child: SizedBox(
            height: 150,
            child: YoutubePlayer(controller: yt!, aspectRatio: 16 / 9),
          ),
        ),
      ]),
    );
  }

  void _newChat() {
    setState(() => current = _newConv());
    _down();
  }

  void _open(Conv c) {
    setState(() => current = c);
    Navigator.pop(context);
    _down();
  }

  Future<void> _delete(Conv c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tx(l, 'Delete this chat?', 'এই চ্যাট মুছবেন?', 'Burahin ang chat na ito?')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tx(l, 'Cancel', 'বাতিল', 'Kanselahin'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tx(l, 'Delete', 'মুছুন', 'Burahin'))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      convs.removeWhere((x) => x.id == c.id);
      if (current.id == c.id) current = _newConv();
    });
    _persist();
  }

  Future<void> send() async {
    final text = ctrl.text.trim();
    if (text.isEmpty || busyId != null) return;
    ctrl.clear();
    Sfx.play(Snd.send);
    final conv = current;
    setState(() {
      conv.msgs.add(Msg('user', text));
      if (conv.title.isEmpty) {
        conv.title = text.length > 30 ? '${text.substring(0, 30)}…' : text;
      }
      conv.updated = DateTime.now().millisecondsSinceEpoch;
      if (!convs.contains(conv)) convs.insert(0, conv);
      busyId = conv.id;
    });
    _persist();
    _down();
    try {
      final token = await FirebaseAuth.instance.currentUser!.getIdToken();
      final history = conv.msgs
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

      final pm = RegExp(r'\[\[PLAY:(.+?)\]\]').firstMatch(reply);
      if (pm != null) {
        final wanted = pm.group(1)!;
        reply = reply.replaceAll(RegExp(r'\[\[PLAY:.+?\]\]'), '').trim();
        final played = await _playSong(wanted);
        if (played != null) {
          reply = '$reply\n🎵 $played'.trim();
        } else {
          reply =
              '$reply\n⚠️ ${tx(l, 'Could not play this song.', 'গানটা চালানো গেল না।', 'Hindi ma-play ang kanta.')}'
                  .trim();
        }
      }

      if (wantPhoto) {
        photoBytes = null;
        photoTried = false;
        await _ensurePhoto();
      }
      Sfx.play(Snd.receive);
      conv.msgs.add(Msg('assistant', reply, photo: wantPhoto && photoBytes != null));
      _memorize(conv);
    } catch (e) {
      conv.msgs.add(Msg(
          'assistant',
          tx(l, 'Oops, I couldn\'t connect 😢 ($e)', 'ইশ, কানেক্ট হতে পারছি না 😢 ($e)',
              'Naku, hindi ako makakonekta 😢 ($e)'),
          err: true));
    }
    conv.updated = DateTime.now().millisecondsSinceEpoch;
    if (mounted) setState(() => busyId = null);
    _persist();
    _down();
  }

  Future<void> _memorize(Conv conv) async {
    _exchanges++;
    if (_exchanges % 2 != 0) return;
    try {
      final token = await FirebaseAuth.instance.currentUser!.getIdToken();
      final all = conv.msgs.where((m) => !m.err).toList();
      final last = all.length > 10 ? all.sublist(all.length - 10) : all;
      await http.post(Uri.parse(workerUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'idToken': token,
            'mode': 'memorize',
            'messages': last.map((m) => {'role': m.role, 'content': m.text}).toList(),
          }));
    } catch (_) {}
  }

  Widget bubble(Msg m) {
    final me = m.role == 'user';
    if (m.photo && photoBytes == null && !photoTried) {
      Future.microtask(_ensurePhoto);
    }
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
          if (m.text.isNotEmpty) LinkText(m.text, style: const TextStyle(fontSize: 16)),
          if (m.photo && photoBytes != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: GestureDetector(
                onTap: () => showPhoto(context, photoBytes!),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(photoBytes!, width: 220, fit: BoxFit.cover),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  String _date(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day}/${d.month}/${d.year}';
  }

  Widget drawer() {
    final list = [...convs]..sort((a, b) => b.updated.compareTo(a.updated));
    return Drawer(
      backgroundColor: const Color(0xFFFFF0F6),
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _newChat();
                },
                icon: const Icon(Icons.add),
                label: Text(tx(l, 'New chat', 'নতুন চ্যাট', 'Bagong chat')),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(tx(l, 'History', 'ইতিহাস', 'Kasaysayan'),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFD9446F))),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Text(tx(l, 'No chats yet', 'এখনো কোনো চ্যাট নেই', 'Wala pang chat'),
                        style: const TextStyle(color: Colors.black45)))
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final c = list[i];
                      return ListTile(
                        selected: c.id == current.id,
                        selectedTileColor: const Color(0xFFFFD0E1),
                        title: Text(c.title.isEmpty ? '...' : c.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(_date(c.updated), style: const TextStyle(fontSize: 12)),
                        onTap: () => _open(c),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () => _delete(c),
                        ),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busyHere = busyId == current.id;
    return Scaffold(
      drawer: drawer(),
      appBar: AppBar(
        title: Text(tx(l, 'Chat with MIMI 🌸', 'MIMI-র সাথে চ্যাট 🌸', 'Chat kay MIMI 🌸')),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: tx(l, 'New chat', 'নতুন চ্যাট', 'Bagong chat'),
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: _newChat,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          if (yt != null) miniPlayer(),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.all(12),
              children: [
                for (final m in current.msgs) bubble(m),
                if (busyHere)
                  const Align(alignment: Alignment.centerLeft, child: TypingBubble()),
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
              IconButton.filled(
                  onPressed: busyId != null ? null : send, icon: const Icon(Icons.send)),
            ]),
          ),
        ]),
      ),
    );
  }
}
