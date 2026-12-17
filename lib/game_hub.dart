import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'call_service.dart';
import 'chess.dart';
import 'firebase_config.dart';
import 'main.dart';
import 'presence.dart';
import 'sfx.dart';
import 'xox.dart';

DocumentReference<Map<String, dynamic>> get gameRef =>
    FirebaseFirestore.instance.collection('games').doc('main');

String nameOfRole(String role) => role == 'admin' ? 'Al-Amin' : 'Fei';

String gameName(String type, Lang l) =>
    type == 'chess' ? tx(l, 'Chess', 'দাবা', 'Chess') : 'XOX';

bool presenceOnline(Map<String, dynamic>? d) {
  if (d == null) return false;
  final ls = (d['lastSeen'] as Timestamp?)?.toDate();
  return d['online'] == true && ls != null && DateTime.now().difference(ls).inSeconds < 60;
}

String? gameResult(String type, List<String> moves) =>
    type == 'xox' ? xoxResult(moves) : chessResult(moves);

Future<Lang> savedLang() async {
  try {
    final p = await SharedPreferences.getInstance();
    final i = p.getInt('lang') ?? 0;
    return Lang.values[i.clamp(0, Lang.values.length - 1)];
  } catch (_) {
    return Lang.en;
  }
}

// "চলো গেম খেলি" / "let's play a game" / "laro tayo" ধরনের লেখা চেনে
bool isGameIntent(String text) {
  final t = text.toLowerCase();
  const gameWords = [
    'game', 'গেম', 'laro', 'xox', 'chess', 'চেস', 'দাবা', 'tic tac', 'tictac'
  ];
  const playWords = [
    'play', 'খেল', 'laro', 'tara', 'চলো', 'চল ', "let's", 'lets', 'gusto'
  ];
  return gameWords.any(t.contains) && playWords.any(t.contains);
}

// ---------------- আমন্ত্রণ শোনার সার্ভিস ----------------
class GameService {
  static StreamSubscription? _sub;
  static bool busy = false;
  static bool _started = false;

  static void init() {
    if (_started) return;
    _started = true;
    FirebaseAuth.instance.authStateChanges().listen((u) {
      _sub?.cancel();
      _sub = null;
      final role = roleOf(u);
      if (role == null) return;
      _sub = gameRef.snapshots().listen((s) async {
        final d = s.data();
        if (d == null || busy) return;
        if (d['status'] != 'invite' || d['host'] == role) return;
        final ts = (d['ts'] as Timestamp?)?.toDate();
        if (ts == null || DateTime.now().difference(ts).inSeconds > 90) return;
        final nav = callNavKey.currentState;
        if (nav == null) return;
        busy = true;
        final lang = await savedLang();
        nav
            .push(MaterialPageRoute(
                builder: (_) => GameInvitePage(
                    lang: lang, type: '${d['type']}', from: '${d['host']}')))
            .whenComplete(() => busy = false);
      }, onError: (_) {});
    });
  }
}

class GameInvitePage extends StatefulWidget {
  final Lang lang;
  final String type, from;
  const GameInvitePage({super.key, required this.lang, required this.type, required this.from});
  @override
  State<GameInvitePage> createState() => _GameInvitePageState();
}

class _GameInvitePageState extends State<GameInvitePage> {
  StreamSubscription? sub;
  Timer? timeout;
  bool accepted = false, closed = false;
  Lang get l => widget.lang;

  @override
  void initState() {
    super.initState();
    Sfx.play(Snd.receive);
    timeout = Timer(const Duration(seconds: 60), _close);
    sub = gameRef.snapshots().listen((s) {
      if (s.data()?['status'] != 'invite') _close();
    });
  }

  @override
  void dispose() {
    timeout?.cancel();
    sub?.cancel();
    super.dispose();
  }

  void _close() {
    if (accepted || closed || !mounted) return;
    closed = true;
    Navigator.of(context).pop();
  }

  Future<void> _accept() async {
    if (closed) return;
    accepted = true;
    try {
      await gameRef.update({'status': 'playing'});
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => GameRoom(lang: l, type: widget.type, online: true, isHost: false)));
  }

  Future<void> _decline() async {
    if (closed) return;
    closed = true;
    try {
      await gameRef.update({'status': 'declined'});
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final who = nameOfRole(widget.from);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFD9446F),
        body: SafeArea(
          child: Column(children: [
            const Spacer(),
            Text(widget.type == 'chess' ? '♟' : '❌⭕', style: const TextStyle(fontSize: 64, color: Colors.white)),
            const SizedBox(height: 16),
            Text('$who 💖',
                style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              tx(l, 'invites you to play ${gameName(widget.type, l)}',
                  'তোমাকে ${gameName(widget.type, l)} খেলতে ডাকছে',
                  'inaanyayahan kang maglaro ng ${gameName(widget.type, l)}'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 16),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _btn(Icons.close, Colors.red, _decline),
                _btn(Icons.check, Colors.green, _accept),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _btn(IconData i, Color c, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          child: Icon(i, color: Colors.white, size: 30),
        ),
      );
}

// ---------------- গেম হাব ----------------
class GameHubPage extends StatefulWidget {
  final Lang lang;
  const GameHubPage({super.key, required this.lang});
  @override
  State<GameHubPage> createState() => _GameHubPageState();
}

class _GameHubPageState extends State<GameHubPage> {
  String game = 'chess';
  Map<String, dynamic>? presence;
  StreamSubscription? sub;
  Timer? clock;
  Lang get l => widget.lang;
  String get me => roleOf(FirebaseAuth.instance.currentUser) ?? 'fei';
  String get other => me == 'admin' ? 'fei' : 'admin';

  @override
  void initState() {
    super.initState();
    sub = FirebaseFirestore.instance.collection('presence').doc(other).snapshots().listen((s) {
      presence = s.data();
      if (mounted) setState(() {});
    }, onError: (_) {});
    clock = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    clock?.cancel();
    super.dispose();
  }

  void _playBot() {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => GameRoom(lang: l, type: game, online: false)));
  }

  void _playHuman() {
    final name = nameOfRole(other);
    if (!presenceOnline(presence)) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('⚪ $name'),
          content: Text(tx(
              l,
              '$name is not connected right now. Try again later, or play with MIMI.',
              '$name এখন কানেক্টেড নেই। পরে চেষ্টা করুন, অথবা MIMI-র সাথে খেলুন।',
              'Hindi konektado si $name ngayon. Subukan ulit mamaya, o maglaro kay MIMI.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ],
        ),
      );
      return;
    }
    gameRef.set({
      'type': game,
      'host': me,
      'guest': other,
      'status': 'invite',
      'moves': <String>[],
      'first': 'host',
      'ts': FieldValue.serverTimestamp(),
    }).catchError((_) {});
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => GameRoom(lang: l, type: game, online: true, isHost: true)));
  }

  Widget _modeCard(String emoji, String title, String sub, VoidCallback onTap) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        leading: Text(emoji, style: const TextStyle(fontSize: 34)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        subtitle: Text(sub),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = nameOfRole(other);
    final online = presenceOnline(presence);
    return Scaffold(
      appBar: AppBar(
        title: Text(tx(l, '🎮 Games', '🎮 গেম', '🎮 Mga Laro')),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(tx(l, 'Choose a game', 'গেম বেছে নিন', 'Pumili ng laro'),
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, children: [
            ChoiceChip(
              label: Text('♟ ${gameName('chess', l)}'),
              selected: game == 'chess',
              onSelected: (_) => setState(() => game = 'chess'),
            ),
            ChoiceChip(
              label: const Text('❌⭕ XOX'),
              selected: game == 'xox',
              onSelected: (_) => setState(() => game = 'xox'),
            ),
          ]),
          const SizedBox(height: 20),
          _modeCard(
            '🤖',
            tx(l, 'Play with MIMI', 'MIMI-র সাথে খেলুন', 'Maglaro kay MIMI'),
            tx(l, 'MIMI plays against you', 'MIMI আপনার সাথে খেলবে', 'Lalaban sa iyo si MIMI'),
            _playBot,
          ),
          _modeCard(
            '💖',
            tx(l, 'Play with $name', '$name-এর সাথে খেলুন', 'Maglaro kay $name'),
            online
                ? tx(l, '🟢 Connected', '🟢 কানেক্টেড', '🟢 Konektado')
                : tx(l, '⚪ Not connected', '⚪ কানেক্টেড নেই', '⚪ Hindi konektado'),
            _playHuman,
          ),
        ]),
      ),
    );
  }
}

// ---------------- গেম রুম (বট ও অনলাইন) ----------------
class GameRoom extends StatefulWidget {
  final Lang lang;
  final String type;
  final bool online, isHost;
  const GameRoom({
    super.key,
    required this.lang,
    required this.type,
    required this.online,
    this.isHost = false,
  });
  @override
  State<GameRoom> createState() => _GameRoomState();
}

class _GameRoomState extends State<GameRoom> {
  Lang get l => widget.lang;
  String get type => widget.type;
  String get me => roleOf(FirebaseAuth.instance.currentUser) ?? 'fei';
  String get other => me == 'admin' ? 'fei' : 'admin';
  String get opp => widget.online ? nameOfRole(other) : 'MIMI';

  List<String> moves = [];
  String status = 'playing';
  String first = 'host';
  bool botFirstMe = true;
  bool thinking = false;
  bool soundedResult = false;
  bool closed = false;
  int _lastCount = 0;
  StreamSubscription? sub;
  Timer? waitTimer, botTimer;

  bool get iAmFirst => widget.online ? (widget.isHost == (first == 'host')) : botFirstMe;
  String? get result => gameResult(type, moves);
  bool get myTurn =>
      status == 'playing' && result == null && ((moves.length % 2 == 0) == iAmFirst);

  @override
  void initState() {
    super.initState();
    if (widget.online) {
      status = widget.isHost ? 'invite' : 'playing';
      sub = gameRef.snapshots().listen(_onDoc, onError: (_) {});
      if (widget.isHost) {
        waitTimer = Timer(const Duration(seconds: 60), () {
          if (status == 'invite' && mounted) {
            _toast(tx(l, '$opp did not answer.', '$opp উত্তর দেয়নি।', 'Hindi sumagot si $opp.'));
            _close();
          }
        });
      }
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeBot());
    }
  }

  @override
  void dispose() {
    sub?.cancel();
    waitTimer?.cancel();
    botTimer?.cancel();
    super.dispose();
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  void _onDoc(DocumentSnapshot<Map<String, dynamic>> s) {
    final d = s.data();
    if (d == null || closed || !mounted) return;
    final st = '${d['status']}';
    if (st == 'declined') {
      _toast(tx(l, '$opp declined.', '$opp রাজি হয়নি।', 'Tinanggihan ni $opp.'));
      _close(notify: false);
      return;
    }
    if (st == 'ended') {
      if (status == 'invite' && widget.isHost) return; // পুরোনো তথ্য, নতুন আমন্ত্রণের অপেক্ষা
      _toast(tx(l, '$opp left the game.', '$opp খেলা ছেড়ে গেছে।', 'Umalis si $opp sa laro.'));
      _close(notify: false);
      return;
    }
    final mv = ((d['moves'] as List?) ?? []).map((e) => '$e').toList();
    setState(() {
      status = st;
      first = '${d['first'] ?? 'host'}';
      final grew = mv.length > _lastCount;
      moves = mv;
      if (grew) {
        final lastByFirst = (mv.length - 1) % 2 == 0;
        if (lastByFirst != iAmFirst) Sfx.play(Snd.receive);
      }
      _lastCount = mv.length;
    });
    if (st == 'playing') waitTimer?.cancel();
    _checkResult();
  }

  void _checkResult() {
    final r = result;
    if (r != null && !soundedResult) {
      soundedResult = true;
      final won = r != 'draw' && ((r == 'first') == iAmFirst);
      Sfx.play(r == 'draw' ? Snd.shy : (won ? Snd.play : Snd.annoyed));
    }
    if (r == null) soundedResult = false;
  }

  Future<void> _move(String m) async {
    if (!myTurn) return;
    Sfx.play(Snd.send);
    final nm = [...moves, m];
    setState(() {
      moves = nm;
      _lastCount = nm.length;
    });
    _checkResult();
    if (widget.online) {
      try {
        await gameRef.update({'moves': nm});
      } catch (e) {
        _toast('$e');
      }
    } else {
      _maybeBot();
    }
  }

  void _maybeBot() {
    if (widget.online || closed || !mounted) return;
    if (result != null) return;
    final botTurn = (moves.length % 2 == 0) != botFirstMe;
    if (!botTurn) return;
    setState(() => thinking = true);
    botTimer?.cancel();
    botTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      final m = type == 'xox' ? xoxBotMove(moves) : chessBotMove(moves);
      setState(() {
        thinking = false;
        if (m != null) moves = [...moves, m];
      });
      if (m != null) Sfx.play(Snd.receive);
      _checkResult();
    });
  }

  Future<void> _again() async {
    soundedResult = false;
    if (widget.online) {
      try {
        await gameRef.update({
          'moves': <String>[],
          'first': first == 'host' ? 'guest' : 'host',
          'status': 'playing',
        });
      } catch (e) {
        _toast('$e');
      }
    } else {
      botTimer?.cancel();
      setState(() {
        moves = [];
        botFirstMe = !botFirstMe;
        thinking = false;
      });
      _maybeBot();
    }
  }

  void _close({bool notify = true}) {
    if (closed) return;
    closed = true;
    if (widget.online && notify) {
      gameRef.update({'status': 'ended'}).catchError((_) {});
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _leave() async {
    final need = widget.online && status == 'playing' && result == null;
    if (need) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tx(l, 'Leave the game?', 'খেলা ছেড়ে যাবেন?', 'Aalis sa laro?')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tx(l, 'Stay', 'থাকুন', 'Manatili'))),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tx(l, 'Leave', 'ছেড়ে যান', 'Umalis'))),
          ],
        ),
      );
      if (ok != true) return;
    }
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final res = result;
    final waiting = widget.online && status == 'invite';
    final iWon = res != null && res != 'draw' && ((res == 'first') == iAmFirst);

    String banner;
    if (waiting) {
      banner = tx(l, 'Waiting for $opp to accept...', '$opp-এর উত্তরের অপেক্ষায়...',
          'Hinihintay si $opp...');
    } else if (res == 'draw') {
      banner = tx(l, "It's a draw 🤝", 'ড্র হয়েছে 🤝', 'Tabla 🤝');
    } else if (res != null) {
      banner = iWon
          ? tx(l, 'You won! 🎉', 'আপনি জিতেছেন! 🎉', 'Panalo ka! 🎉')
          : tx(l, '$opp won 😅', '$opp জিতেছে 😅', 'Nanalo si $opp 😅');
    } else if (thinking) {
      banner = tx(l, '$opp is thinking...', '$opp ভাবছে...', 'Nag-iisip si $opp...');
    } else if (myTurn) {
      banner = tx(l, 'Your turn', 'আপনার পালা', 'Ikaw na');
    } else {
      banner = tx(l, "$opp's turn", '$opp-এর পালা', 'Turn ni $opp');
    }

    final String sym = type == 'xox'
        ? (iAmFirst ? '❌' : '⭕')
        : (iAmFirst ? tx(l, 'White', 'সাদা', 'Puti') : tx(l, 'Black', 'কালো', 'Itim'));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('${gameName(type, l)} · $opp'),
          backgroundColor: Colors.transparent,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: Text(banner,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ),
              if (!waiting)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(tx(l, 'You are $sym', 'আপনি $sym', 'Ikaw ay $sym'),
                      style: const TextStyle(color: Colors.black54)),
                ),
              Expanded(
                child: Center(
                  child: waiting
                      ? const CircularProgressIndicator()
                      : (type == 'xox'
                          ? XoxView(moves: moves, enabled: myTurn, onMove: _move)
                          : ChessView(
                              moves: moves,
                              iAmWhite: iAmFirst,
                              enabled: myTurn,
                              onMove: _move)),
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                if (res != null)
                  FilledButton.icon(
                    onPressed: _again,
                    icon: const Icon(Icons.replay),
                    label: Text(tx(l, 'Play again', 'আবার খেলুন', 'Laro ulit')),
                  ),
                OutlinedButton.icon(
                  onPressed: _leave,
                  icon: const Icon(Icons.exit_to_app),
                  label: Text(waiting
                      ? tx(l, 'Cancel', 'বাতিল', 'Kanselahin')
                      : tx(l, 'Leave', 'বের হন', 'Umalis')),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
