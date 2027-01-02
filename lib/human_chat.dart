import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'call_service.dart';
import 'emoji_picker.dart';
import 'firebase_config.dart';
import 'main.dart';
import 'media_widgets.dart';
import 'notify.dart';
import 'partner_config.dart';
import 'rec_platform.dart';
import 'rich_text.dart';
import 'sfx.dart';
import 'typing_dots.dart';

typedef Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

const reactEmojis = ['❤️', '😂', '😮', '😢', '👍', '🙏'];
const maxVoiceSecs = 90;
const maxMediaBytes = 600 * 1024;
const autoDelay = Duration(minutes: 3);

class HumanChatPage extends StatefulWidget {
  final Lang lang;
  const HumanChatPage({super.key, required this.lang});
  @override
  State<HumanChatPage> createState() => _HumanChatPageState();
}

class _HumanChatPageState extends State<HumanChatPage> with WidgetsBindingObserver {
  final ctrl = TextEditingController();
  final focus = FocusNode();
  final db = FirebaseFirestore.instance;
  final _rec = AudioRecorder();
  Lang get l => widget.lang;
  User get user => FirebaseAuth.instance.currentUser!;
  bool get admin => (user.email ?? '').toLowerCase() == adminEmail;
  String get me => admin ? 'admin' : 'fei';
  String get other => admin ? 'fei' : 'admin';
  String get otherName => admin ? '${Partner.name} 💖' : 'Al-Amin 💖';
  String get trLang => admin ? 'bn' : 'fil';

  bool fg = true;
  Timer? clock, typingStop, recTimer;
  DateTime? lastTypingWrite;
  Map<String, dynamic>? presence;
  Map<String, dynamic>? replyTo;
  QuerySnapshot<Map<String, dynamic>>? lastUnseen;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? unseenSub, soundSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? presenceSub;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> chatStream;
  String? lastTopId;
  bool firstSnap = true;

  bool recording = false;
  int recSecs = 0;
  String? recPath;
  List<Doc> _all = [];
  final Map<String, Uint8List> _imgCache = {};
  final Set<String> _trBusy = {}, _trFailed = {}, _autoDone = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Notify.humanChatOpen = true;
    chatStream = db
        .collection('chat')
        .orderBy('ts', descending: true)
        .limit(100)
        .snapshots(includeMetadataChanges: true);

    presenceSub = db.collection('presence').doc(other).snapshots().listen((s) {
      presence = s.data();
      if (mounted) setState(() {});
    }, onError: (_) {});

    clock = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) setState(() {});
      _checkAuto();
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

    soundSub = db
        .collection('chat')
        .orderBy('ts', descending: true)
        .limit(1)
        .snapshots()
        .listen((s) {
      if (s.docs.isEmpty) {
        firstSnap = false;
        return;
      }
      final d = s.docs.first;
      if (d.metadata.hasPendingWrites) return;
      if (firstSnap) {
        firstSnap = false;
        lastTopId = d.id;
        return;
      }
      if (d.id != lastTopId) {
        lastTopId = d.id;
        if (d.data()['from'] != me) Sfx.play(Snd.receive);
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Notify.humanChatOpen = false;
    clock?.cancel();
    typingStop?.cancel();
    recTimer?.cancel();
    unseenSub?.cancel();
    soundSub?.cancel();
    presenceSub?.cancel();
    _setTyping(false);
    _rec.dispose();
    ctrl.dispose();
    focus.dispose();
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
    setState(() {});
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

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _checkAuto() async {
    if (admin || _all.isEmpty) return;
    final last = _all.first;
    final d = last.data();
    if (d['from'] != 'fei' || d['unsent'] == true) return;
    final ts = (d['ts'] as Timestamp?)?.toDate();
    if (ts == null) return;
    final now = DateTime.now();
    if (now.difference(ts) < autoDelay) return;
    for (final x in _all) {
      if (x.data()['from'] == 'mimi') {
        final t = (x.data()['ts'] as Timestamp?)?.toDate();
        if (t == null || now.difference(t) < const Duration(minutes: 10)) return;
        break;
      }
    }
    if (!_autoDone.add(last.id)) return;
    final type = d['type'] ?? 'text';
    final txt = type == 'text'
        ? '${d['text'] ?? ''}'
        : (type == 'image' ? '(sent a photo)' : '(sent a voice message)');
    try {
      final token = await user.getIdToken();
      final res = await http.post(Uri.parse(workerUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'idToken': token, 'mode': 'autoreply', 'text': txt}));
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      if (res.statusCode != 200) throw '${data['error']}';
      final out = ((data['reply'] as String?) ?? '').trim();
      if (out.isEmpty) throw 'empty';
      await db.collection('chat').doc('auto_${last.id}').set({
        'from': 'mimi',
        'name': 'MIMI',
        'type': 'text',
        'text': out,
        'ts': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 24))),
        'delivered': true,
        'seen': true,
      });
    } catch (_) {}
  }

  Future<void> _post(Map<String, dynamic> extra) async {
    final rep = replyTo;
    if (mounted) setState(() => replyTo = null);
    Sfx.play(Snd.send);
    try {
      await db.collection('chat').add({
        'from': me,
        'name': user.displayName ?? '',
        'ts': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 24))),
        'delivered': false,
        'seen': false,
        if (rep != null) 'replyTo': rep,
        ...extra,
      });
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> send() async {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    ctrl.clear();
    typingStop?.cancel();
    lastTypingWrite = null;
    _setTyping(false);
    await _post({'type': 'text', 'text': t});
  }

  void _insertEmoji(String e) {
    final text = ctrl.text;
    final sel = ctrl.selection;
    final pos = sel.isValid ? sel.start : text.length;
    final nt = text.replaceRange(pos, sel.isValid ? sel.end : pos, e);
    ctrl.value = TextEditingValue(
      text: nt,
      selection: TextSelection.collapsed(offset: pos + e.length),
    );
    setState(() {});
    focus.requestFocus();
  }

  Future<void> sendPhoto() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 900, imageQuality: 60);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (bytes.length > maxMediaBytes) {
        _snack(tx(l, 'Photo is too large', 'ছবিটা অনেক বড়', 'Masyadong malaki ang larawan'));
        return;
      }
      await _post({'type': 'image', 'text': '', 'img': base64Encode(bytes)});
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> startRec() async {
    try {
      if (!await _rec.hasPermission()) {
        _snack(tx(l, 'Microphone permission needed', 'মাইক্রোফোনের অনুমতি দিন',
            'Kailangan ang pahintulot sa mikropono'));
        return;
      }
      final path = await RecPlatform.tempPath();
      await _rec.start(
        const RecordConfig(
            encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1),
        path: path,
      );
      recPath = path;
      recSecs = 0;
      recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        recSecs++;
        if (recSecs >= maxVoiceSecs) {
          stopRec(send: true);
        } else if (mounted) {
          setState(() {});
        }
      });
      if (mounted) setState(() => recording = true);
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> stopRec({required bool send}) async {
    recTimer?.cancel();
    final secs = recSecs;
    String? path;
    try {
      path = await _rec.stop();
    } catch (_) {}
    path ??= recPath;
    if (mounted) setState(() => recording = false);
    if (path == null) return;
    try {
      if (send && secs >= 1) {
        final bytes = await RecPlatform.readBytes(path);
        if (bytes.lengthInBytes > maxMediaBytes) {
          _snack(tx(l, 'Voice message is too long', 'ভয়েস মেসেজ অনেক বড়',
              'Masyadong mahaba ang voice message'));
        } else {
          await _post({'type': 'audio', 'text': '', 'aud': base64Encode(bytes), 'dur': secs});
        }
      }
      await RecPlatform.cleanup(path);
    } catch (e) {
      _snack('$e');
    }
  }

  void _ensureTr(List<Doc> docs) {
    final tgt = trLang;
    for (final d in docs) {
      final m = d.data();
      if (m['from'] == me || m['unsent'] == true) continue;
      if (m['from'] == 'mimi' && !admin) continue;
      if ((m['type'] ?? 'text') != 'text') continue;
      final text = '${m['text'] ?? ''}'.trim();
      if (text.isEmpty) continue;
      final tr = m['tr'] as Map?;
      if (tr != null && tr[tgt] != null) continue;
      final key = '${d.id}_$tgt';
      if (_trBusy.contains(key) || _trFailed.contains(key)) continue;
      _trBusy.add(key);
      _translate(d, text, tgt, key);
    }
  }

  Future<void> _translate(Doc d, String text, String tgt, String key) async {
    try {
      final token = await user.getIdToken();
      final res = await http.post(Uri.parse(workerUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'idToken': token, 'mode': 'translate', 'text': text, 'target': tgt}));
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      if (res.statusCode != 200) throw '${data['error']}';
      final out = ((data['reply'] as String?) ?? '').trim();
      if (out.isEmpty) throw 'empty';
      await d.reference.update({'tr.$tgt': out});
    } catch (_) {
      _trFailed.add(key);
    }
    _trBusy.remove(key);
  }

  String _label(Map<String, dynamic> d) {
    final type = d['type'] ?? 'text';
    if (type == 'image') return '📷 ${tx(l, 'Photo', 'ছবি', 'Larawan')}';
    if (type == 'audio') return '🎤 ${tx(l, 'Voice message', 'ভয়েস মেসেজ', 'Voice message')}';
    return '${d['text'] ?? ''}';
  }

  void _startReply(Doc doc) {
    final d = doc.data();
    if (d['unsent'] == true) return;
    setState(() => replyTo = {'id': doc.id, 'text': _label(d), 'from': d['from']});
    focus.requestFocus();
  }

  Future<void> _react(Doc doc, String? emoji) async {
    try {
      await doc.reference.update({'reactions.$me': emoji ?? FieldValue.delete()});
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _copy(Doc doc) async {
    await Clipboard.setData(ClipboardData(text: '${doc.data()['text'] ?? ''}'));
    _snack(tx(l, 'Copied', 'কপি হয়েছে', 'Na-copy'));
  }

  Future<void> _deleteForMe(Doc doc) async {
    try {
      await doc.reference.update({'deletedFor': FieldValue.arrayUnion([me])});
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _unsend(Doc doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tx(l, 'Unsend message?', 'মেসেজ আনসেন্ট করবেন?', 'I-unsend ang mensahe?')),
        content: Text(tx(l, 'It will be removed for everyone.', 'এটা সবার কাছ থেকে মুছে যাবে।',
            'Mawawala ito para sa lahat.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tx(l, 'Cancel', 'বাতিল', 'Kanselahin'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tx(l, 'Unsend', 'আনসেন্ট', 'Unsend'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await doc.reference.update({'unsent': true, 'text': '', 'img': '', 'aud': ''});
    } catch (e) {
      _snack('$e');
    }
  }

  void _options(Doc doc) {
    final d = doc.data();
    final mine = d['from'] == me;
    final unsent = d['unsent'] == true;
    final isText = (d['type'] ?? 'text') == 'text';
    final reacts = d['reactions'] as Map?;
    final myReact = reacts == null ? null : reacts[me] as String?;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!unsent)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final e in reactEmojis)
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(ctx);
                      _react(doc, myReact == e ? null : e);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                          color: myReact == e ? const Color(0xFFFFD0E1) : null,
                          shape: BoxShape.circle),
                      child: Text(e, style: const TextStyle(fontSize: 28)),
                    ),
                  ),
              ]),
            ),
          if (!unsent)
            ListTile(
              leading: const Icon(Icons.reply),
              title: Text(tx(l, 'Reply', 'রিপ্লাই', 'Reply')),
              onTap: () {
                Navigator.pop(ctx);
                _startReply(doc);
              },
            ),
          if (!unsent && isText)
            ListTile(
              leading: const Icon(Icons.copy),
              title: Text(tx(l, 'Copy', 'কপি', 'Kopyahin')),
              onTap: () {
                Navigator.pop(ctx);
                _copy(doc);
              },
            ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(tx(l, 'Delete for me', 'আমার কাছ থেকে মুছুন', 'Burahin para sa akin')),
            onTap: () {
              Navigator.pop(ctx);
              _deleteForMe(doc);
            },
          ),
          if (mine && !unsent)
            ListTile(
              leading: const Icon(Icons.undo, color: Colors.red),
              title: Text(
                  tx(l, 'Unsend (delete for everyone)', 'আনসেন্ট (সবার কাছ থেকে মুছুন)',
                      'Unsend (burahin para sa lahat)'),
                  style: const TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(ctx);
                _unsend(doc);
              },
            ),
        ]),
      ),
    );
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

  Widget ticks(Doc d) {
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

  Widget replyPreview(Map rep) {
    final byMe = rep['from'] == me;
    final who = byMe ? tx(l, 'You', 'আপনি', 'Ikaw') : otherName;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
        border: const Border(left: BorderSide(color: Color(0xFFD9446F), width: 3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(who,
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFD9446F))),
        Text('${rep['text'] ?? ''}',
            maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
      ]),
    );
  }

  Widget _body(Doc doc, Map<String, dynamic> d, bool mine) {
    final type = d['type'] ?? 'text';
    if (type == 'image') {
      final b64 = (d['img'] as String?) ?? '';
      if (b64.isEmpty) return const SizedBox.shrink();
      final bytes = _imgCache.putIfAbsent(doc.id, () => base64Decode(b64));
      return GestureDetector(
        onTap: () => showPhoto(context, bytes),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(bytes, width: 220, fit: BoxFit.cover, gaplessPlayback: true),
        ),
      );
    }
    if (type == 'audio') {
      final b64 = (d['aud'] as String?) ?? '';
      if (b64.isEmpty) return const SizedBox.shrink();
      return VoiceBubble(key: ValueKey('v${doc.id}'), b64: b64, secs: (d['dur'] as int?) ?? 1);
    }
    final orig = '${d['text'] ?? ''}';
    final tr = d['tr'] as Map?;
    final translated = (mine || tr == null) ? null : tr[trLang] as String?;
    final showTr =
        translated != null && translated.trim().isNotEmpty && translated.trim() != orig.trim();
    if (!showTr) return LinkText(orig, style: const TextStyle(fontSize: 16));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LinkText(translated, style: const TextStyle(fontSize: 16)),
      const SizedBox(height: 4),
      Text('🌐 $orig',
          style: const TextStyle(fontSize: 12, color: Colors.black54, fontStyle: FontStyle.italic)),
    ]);
  }

  Widget messageItem(Doc doc) {
    final d = doc.data();
    final mine = d['from'] == me;
    final fromMimi = d['from'] == 'mimi';
    final unsent = d['unsent'] == true;
    final ts = (d['ts'] as Timestamp?)?.toDate() ?? DateTime.now();
    final rep = d['replyTo'] as Map?;
    final reacts = d['reactions'] as Map?;
    final reactList = reacts == null ? <String>[] : reacts.values.whereType<String>().toList();

    final bubble = Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
      decoration: BoxDecoration(
        color: mine
            ? const Color(0xFFFFB6D0)
            : (fromMimi ? const Color(0xFFFFF3C4) : Colors.white),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (fromMimi)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('MIMI 🌸',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFD9446F))),
            ),
          if (rep != null && !unsent)
            Align(alignment: Alignment.centerLeft, child: replyPreview(rep)),
          Align(
            alignment: Alignment.centerLeft,
            child: unsent
                ? Text(
                    '🚫 ${tx(l, 'This message was unsent', 'মেসেজটি আনসেন্ট করা হয়েছে', 'Na-unsend ang mensahe')}',
                    style: const TextStyle(
                        fontSize: 15, fontStyle: FontStyle.italic, color: Colors.black54))
                : _body(doc, d, mine),
          ),
          const SizedBox(height: 2),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(fmtTime(ts), style: const TextStyle(fontSize: 11, color: Colors.black54)),
            if (mine && !unsent) ...[const SizedBox(width: 4), ticks(doc)],
          ]),
        ],
      ),
    );

    final content = Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          bubble,
          if (reactList.isNotEmpty && !unsent)
            Transform.translate(
              offset: const Offset(0, -8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFD0E1)),
                ),
                child: Text(reactList.join(' '), style: const TextStyle(fontSize: 14)),
              ),
            ),
        ],
      ),
    );

    return Dismissible(
      key: ValueKey(doc.id),
      direction: unsent ? DismissDirection.none : DismissDirection.startToEnd,
      dismissThresholds: const {DismissDirection.startToEnd: 0.2},
      confirmDismiss: (_) async {
        _startReply(doc);
        return false;
      },
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 16),
        child: const Icon(Icons.reply, color: Color(0xFFD9446F)),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPress: () => _options(doc),
        child: content,
      ),
    );
  }

  Widget replyBar() {
    final rep = replyTo!;
    final byMe = rep['from'] == me;
    final who = byMe ? tx(l, 'You', 'আপনি', 'Ikaw') : otherName;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: const Border(left: BorderSide(color: Color(0xFFD9446F), width: 3)),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tx(l, 'Replying to $who', '$who-কে রিপ্লাই', 'Sinasagot si $who'),
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFD9446F))),
            Text('${rep['text'] ?? ''}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
          ]),
        ),
        IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: () => setState(() => replyTo = null)),
      ]),
    );
  }

  Widget inputBar() {
    if (recording) {
      final m = recSecs ~/ 60, s = recSecs % 60;
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Row(children: [
          IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => stopRec(send: false)),
          const Icon(Icons.fiber_manual_record, color: Colors.red, size: 14),
          const SizedBox(width: 6),
          Text('$m:${s.toString().padLeft(2, '0')}'),
          const Spacer(),
          Text(tx(l, 'Recording...', 'রেকর্ড হচ্ছে...', 'Nagre-record...')),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: () => stopRec(send: true), icon: const Icon(Icons.send)),
        ]),
      );
    }
    final hasText = ctrl.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 12, 12),
      child: Row(children: [
        IconButton(
            onPressed: sendPhoto,
            icon: const Icon(Icons.photo_outlined, color: Color(0xFFD9446F))),
        IconButton(
            onPressed: () => showRomanticEmojiPicker(context, _insertEmoji),
            icon: const Text('❤️', style: TextStyle(fontSize: 20))),
        Expanded(
          child: TextField(
            controller: ctrl,
            focusNode: focus,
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
        IconButton.filled(
            onPressed: hasText ? send : startRec,
            icon: Icon(hasText ? Icons.send : Icons.mic)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final on = isOnline(presence);
    final typing = isTyping(presence);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(otherName, style: const TextStyle(fontSize: 18)),
          Text(statusText(presence),
              style: TextStyle(
                  fontSize: 12,
                  color: on ? Colors.green.shade700 : Colors.black54,
                  fontWeight: FontWeight.normal)),
        ]),
        actions: [
          IconButton(
              tooltip: 'Voice call',
              icon: const Icon(Icons.call, color: Color(0xFFD9446F)),
              onPressed: () => CallService.start(context, 'audio')),
          IconButton(
              tooltip: 'Video call',
              icon: const Icon(Icons.videocam, color: Color(0xFFD9446F)),
              onPressed: () => CallService.start(context, 'video')),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: chatStream,
              builder: (ctx, snap) {
                if (snap.hasError) return Center(child: Text('${snap.error}'));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                _all = snap.data!.docs;
                final now = DateTime.now();
                final docs = <Doc>[];
                for (final x in snap.data!.docs) {
                  final dd = x.data();
                  final ts = (dd['ts'] as Timestamp?)?.toDate();
                  // ক্লাউড (Firestore TTL) নিজে ২৪ ঘণ্টা পর সার্ভারের সময় দিয়ে মুছে ফেলে;
                  // এখানে আমরা শুধু লুকাই (৩০ ঘণ্টা বাফারসহ), কখনো নিজে থেকে মুছি না,
                  // যাতে কোনো ডিভাইসের ভুল ঘড়ি সত্যিকারের মেসেজ হারিয়ে না ফেলে।
                  if (ts != null && now.difference(ts) > const Duration(hours: 30)) {
                    continue;
                  }
                  final del = dd['deletedFor'] as List?;
                  if (del != null && del.contains(me)) continue;
                  docs.add(x);
                }
                _ensureTr(docs);
                if (docs.isEmpty && !typing) {
                  return Center(
                      child: Text(tx(l, 'Say hi 👋', 'একটা হাই বলুন 👋', 'Mag-hi ka 👋')));
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length + (typing ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (typing && i == 0) {
                      return const Align(
                          alignment: Alignment.centerLeft, child: TypingBubble());
                    }
                    return messageItem(docs[typing ? i - 1 : i]);
                  },
                );
              },
            ),
          ),
          if (replyTo != null) replyBar(),
          inputBar(),
        ]),
      ),
    );
  }
}
