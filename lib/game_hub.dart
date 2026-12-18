import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'call_service.dart';
import 'celebration.dart';
import 'chess.dart';
import 'connect4.dart';
import 'dots.dart';
import 'firebase_config.dart';
import 'game_seed.dart';
import 'hide_seek.dart';
import 'ludo.dart';
import 'main.dart';
import 'memory_match.dart';
import 'number_guess.dart';
import 'presence.dart';
import 'sfx.dart';
import 'word_chain.dart';
import 'xox.dart';

DocumentReference<Map<String, dynamic>> get gameRef =>
    FirebaseFirestore.instance.collection('games').doc('main');

String nameOfRole(String role) => role == 'admin' ? 'Al-Amin' : 'Fei';

const gameTypes = ['chess', 'xox', 'c4', 'ludo', 'dots', 'mem', 'num', 'word', 'hide'];

String gameName(String type, Lang l) {
  switch (type) {
    case 'chess':
      return tx(l, 'Chess', 'দাবা', 'Chess');
    case 'xox':
      return 'XOX';
    case 'c4':
      return tx(l, '4 in a Row', '৪ ইন আ রো', '4 in a Row');
    case 'ludo':
      return tx(l, 'Ludo', 'লুডু', 'Ludo');
    case 'mem':
      return tx(l, 'Memory Match', 'মেমরি ম্যাচ', 'Memory Match');
    case 'num':
      return tx(l, 'Number Guess', 'সংখ্যা অনুমান', 'Hulaan ang Numero');
    case 'word':
      return tx(l, 'Word Chain', 'শব্দ শিকল', 'Word Chain');
    case 'hide':
      return tx(l, 'Hide & Seek', 'লুকোচুরি', 'Taguan');
    default:
      return 'Dots & Boxes';
  }
}

String gameEmoji(String type) {
  switch (type) {
    case 'chess':
      return '♟';
    case 'xox':
      return '❌⭕';
    case 'c4':
      return '🔴🟡';
    case 'ludo':
      return '🎲';
    case 'mem':
      return '🧠';
    case 'num':
      return '🔢';
    case 'word':
      return '🔤';
    case 'hide':
      return '🙈';
    default:
      return '🔲';
  }
}

bool presenceOnline(Map<String, dynamic>? d) {
  if (d == null) return false;
  final ls = (d['lastSeen'] as Timestamp?)?.toDate();
  return d['online'] == true && ls != null && DateTime.now().difference(ls).inSeconds < 60;
}

// 'first' / 'second' / 'draw' / null
String? gameResult(String type, List<String> moves) {
  switch (type) {
    case 'xox':
      return xoxResult(moves);
    case 'c4':
      return c4Result(moves);
    case 'ludo':
      return ludoResult(moves);
    case 'dots':
      return dotsResult(moves);
    case 'mem':
      return memResult(moves);
    case 'num':
      return numResult(moves);
    case 'word':
      return wordResult(moves);
    case 'hide':
      return hideResult(moves);
    default:
      return chessResult(moves);
  }
}

// এখন কার পালা: 0 = প্রথম খেলোয়াড়, 1 = দ্বিতীয়, -1 = খেলা শেষ
int turnOf(String type, List<String> moves) {
  if (gameResult(type, moves) != null) return -1;
  if (type == 'ludo') return ludoTurn(moves);
  if (type == 'dots') return dotsTurn(moves);
  if (type == 'mem') return memTurn(moves);
  if (type == 'hide') return hideTurn(moves);
  return moves.length % 2;
}

String? botMoveFor(String type, List<String> moves) {
  switch (type) {
    case 'xox':
      return xoxBotMove(moves);
    case 'c4':
      return c4BotMove(moves);
    case 'ludo':
      return ludoBotMove(moves);
    case 'dots':
      return dotsBotMove(moves);
    case 'mem':
      return memBotMove(moves);
    case 'num':
      return numBotMove(moves);
    case 'word':
      return wordBotMove(moves);
    case 'hide':
      return hideBotMove(moves);
    default:
      return chessBotMove(moves);
  }
}

Future<Lang> savedLang() async {
  try {
    final p = await SharedPreferences.getInstance();
    final i = p.getInt('lang') ?? 0;
    return Lang.values[i.clamp(0, Lang.values.length - 1)];
  } catch (_) {
    return Lang.en;
  }
}

// (আর ব্যবহার হয় না, কিন্তু রেখে দেওয়া হলো যাতে কিছু না ভাঙে)
bool isGameIntent(String text) {
  final t = text.toLowerCase();
  const gameWords = ['game', 'গেম', 'laro', 'xox', 'chess', 'চেস', 'দাবা', 'tic tac', 'tictac'];
  const playWords = ['play', 'খেল', 'laro', 'tara', 'চলো', 'চল ', "let's", 'lets', 'gusto'];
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
            Text(gameEmoji(widget.type),
                style: const TextStyle(fontSize: 64, color: Colors.white)),
            const SizedBox(height: 16),
            Text('$who 💖',
                style: const TextStyle(
                    color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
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
      'seed': Random().nextInt(1 << 30),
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
          Wrap(spacing: 10, runSpacing: 4, children: [
            for (final g in gameTypes)
              ChoiceChip(
                label: Text('${gameEmoji(g)} ${gameName(g, l)}'),
                selected: game == g,
                onSelected: (_) => setState(() => game = g),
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
  bool celebrate = false;
  bool closed = false;
  int _lastCount = 0;
  StreamSubscription? sub;
  Timer? waitTimer, botTimer;

  bool get iAmFirst => widget.online ? (widget.isHost == (first == 'host')) : botFirstMe;
  int get myIdx => iAmFirst ? 0 : 1;
  String? get result => gameResult(type, moves);
  int get turn => turnOf(type, moves);
  bool get myTurn => status == 'playing' && result == null && turn == myIdx;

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
      gameSeed = Random().nextInt(1 << 30);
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
      if (status == 'invite' && widget.isHost) return;
      _toast(tx(l, '$opp left the game.', '$opp খেলা ছেড়ে গেছে।', 'Umalis si $opp sa laro.'));
      _close(notify: false);
      return;
    }
    final mv = ((d['moves'] as List?) ?? []).map((e) => '$e').toList();
    setState(() {
      gameSeed = (d['seed'] as num?)?.toInt() ?? 0;
      status = st;
      first = '${d['first'] ?? 'host'}';
      final grew = mv.length > _lastCount;
      moves = mv;
      if (grew) {
        final mover = turnOf(type, mv.sublist(0, mv.length - 1));
        if (mover != myIdx) Sfx.play(Snd.receive);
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
      Sfx.play(r == 'draw' ? Snd.shy : (won ? Snd.birthday : Snd.annoyed));
      if (won && mounted) setState(() => celebrate = true);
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
    final botIdx = botFirstMe ? 1 : 0;
    if (turn != botIdx) return;
    setState(() => thinking = true);
    botTimer?.cancel();
    final delay = type == 'ludo'
        ? 900
        : (type == 'hide' && moves.isEmpty ? 2500 : (type == 'word' || type == 'mem' ? 900 : 600));
    botTimer = Timer(Duration(milliseconds: delay), () {
      if (!mounted) return;
      final m = botMoveFor(type, moves);
      setState(() {
        thinking = false;
        if (m != null) moves = [...moves, m];
      });
      if (m != null) Sfx.play(Snd.receive);
      _checkResult();
      if (m != null) _maybeBot();
    });
  }

  Future<void> _again() async {
    soundedResult = false;
    celebrate = false;
    final newSeed = Random().nextInt(1 << 30);
    if (widget.online) {
      try {
        await gameRef.update({
          'moves': <String>[],
          'first': first == 'host' ? 'guest' : 'host',
          'seed': newSeed,
          'status': 'playing',
        });
      } catch (e) {
        _toast('$e');
      }
    } else {
      botTimer?.cancel();
      setState(() {
        gameSeed = newSeed;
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

  Widget _boardView() {
    switch (type) {
      case 'xox':
        return XoxView(moves: moves, enabled: myTurn, onMove: _move);
      case 'c4':
        return C4View(moves: moves, enabled: myTurn, onMove: _move);
      case 'dots':
        return DotsView(moves: moves, enabled: myTurn, onMove: _move);
      case 'ludo':
        return LudoView(moves: moves, me: myIdx, enabled: myTurn, onMove: _move);
      case 'mem':
        return MemView(moves: moves, enabled: myTurn, onMove: _move);
      case 'num':
        return NumView(moves: moves, enabled: myTurn, myIdx: myIdx, lang: l, onMove: _move);
      case 'word':
        return WordView(moves: moves, enabled: myTurn, lang: l, onMove: _move);
      case 'hide':
        return HideView(moves: moves, me: myIdx, enabled: myTurn, lang: l, onMove: _move);
      default:
        return ChessView(moves: moves, iAmWhite: iAmFirst, enabled: myTurn, onMove: _move);
    }
  }

  String _symbol() {
    switch (type) {
      case 'xox':
        return iAmFirst ? '❌' : '⭕';
      case 'c4':
        return iAmFirst ? '🔴' : '🟡';
      case 'hide':
        return iAmFirst
            ? tx(l, 'the Hider 🫣', 'লুকানোর দলে 🫣', 'ang Magtatago 🫣')
            : tx(l, 'the Seeker 🔍', 'খোঁজার দলে 🔍', 'ang Maghahanap 🔍');
      case 'ludo':
      case 'dots':
      case 'mem':
      case 'num':
      case 'word':
        return iAmFirst ? '🔴' : '🔵';
      default:
        return iAmFirst ? tx(l, 'White', 'সাদা', 'Puti') : tx(l, 'Black', 'কালো', 'Itim');
    }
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

    final sym = _symbol();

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
        body: Stack(children: [
          SafeArea(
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
                    child: waiting ? const CircularProgressIndicator() : _boardView(),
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
          if (celebrate)
            Positioned.fill(
              child: WinCelebration(
                title: tx(l, 'You won! 🎉', 'আপনি জিতেছেন! 🎉', 'Panalo ka! 🎉'),
                subtitle: tx(l, 'MIMI is clapping for you 👏🌸', 'MIMI আপনার জন্য হাততালি দিচ্ছে 👏🌸',
                    'Pumapalakpak si MIMI para sa iyo 👏🌸'),
                tapText: tx(l, 'Tap to continue', 'চালিয়ে যেতে ট্যাপ করুন', 'I-tap para magpatuloy'),
                onClose: () {
                  if (mounted) setState(() => celebrate = false);
                },
              ),
            ),
        ]),
      ),
    );
  }
}
