import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_config.dart';
import 'auth_page.dart';
import 'mimi_chat.dart';
import 'human_chat.dart';
import 'admin_page.dart';
import 'presence.dart';
import 'call_service.dart';
import 'notify.dart';
import 'sfx.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptions);
  Presence.init();
  CallService.init();
  Notify.init();
  runApp(const MimiApp());
}

class MimiApp extends StatelessWidget {
  const MimiApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'MIMI',
        navigatorKey: callNavKey,
        scaffoldMessengerKey: Notify.messengerKey,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: const Color(0xFFFF6FA5),
          scaffoldBackgroundColor: const Color(0xFFFFF0F6),
        ),
        home: const HomePage(),
      );
}

enum Face { normal, happy, sleeping, sad, hungry, curious, annoyed, angry, shy }

enum Lang { en, bn, fil }

const Map<Lang, String> langNames = {
  Lang.en: 'English',
  Lang.bn: 'বাংলা',
  Lang.fil: 'Filipino',
};

const Map<Lang, Map<String, String>> strings = {
  Lang.en: {
    'hi': "Hi! I'm MIMI 🌸",
    'sleepingNow': 'Shh... MIMI is sleeping 💤',
    'tired': "I'm so tired... 😴",
    'goodnight': 'Good night... 💤',
    'wake': 'I woke up! ☀️',
    'yum': 'Yum yum! 🍓',
    'playMsg': "Yay! Let's play more! 🎾",
    'curious': 'Hm? What is it? 👀',
    'annoyed': 'Hmph... stop poking me 😒',
    'angry': "I'm ANGRY! 😠💢",
    'shy': "Hehe... you're making me blush 😳",
    'sadMsg': "I'm feeling sad... 🥺",
    'hungryMsg': "I'm hungry... 🍽️",
    'feed': '🍓 Feed',
    'play': '🎾 Play',
    'sleep': '🌙 Sleep',
    'wakeBtn': '☀️ Wake up',
    'settings': 'Settings',
    'language': 'Language',
  },
  Lang.bn: {
    'hi': 'হাই! আমি MIMI 🌸',
    'sleepingNow': 'শশশ... MIMI ঘুমাচ্ছে 💤',
    'tired': 'আমি খুব ক্লান্ত... 😴',
    'goodnight': 'শুভরাত্রি... 💤',
    'wake': 'ঘুম থেকে উঠলাম! ☀️',
    'yum': 'ইয়াম ইয়াম! 🍓',
    'playMsg': 'ইয়াহুউ! আরও খেলি! 🎾',
    'curious': 'উঁ? কী হলো? 👀',
    'annoyed': 'উফ্‌, বিরক্ত করো না তো! 😒',
    'angry': 'আমি রেগে গেছি! 😠💢',
    'shy': 'ইশ্‌, লজ্জা লাগছে... 😳',
    'sadMsg': 'আমার মন খারাপ... 🥺',
    'hungryMsg': 'আমার খিদে পেয়েছে... 🍽️',
    'feed': '🍓 খাওয়াও',
    'play': '🎾 খেলো',
    'sleep': '🌙 ঘুমাও',
    'wakeBtn': '☀️ জাগাও',
    'settings': 'সেটিংস',
    'language': 'ভাষা',
  },
  Lang.fil: {
    'hi': 'Hi! Ako si MIMI 🌸',
    'sleepingNow': 'Shh... natutulog si MIMI 💤',
    'tired': 'Pagod na pagod ako... 😴',
    'goodnight': 'Good night... 💤',
    'wake': 'Gising na ako! ☀️',
    'yum': 'Yum yum! Sarap! 🍓',
    'playMsg': 'Yehey! Laro pa tayo! 🎾',
    'curious': 'Hmm? Ano yun? 👀',
    'annoyed': 'Hmp... tigilan mo na ako 😒',
    'angry': 'Galit na ako! 😠💢',
    'shy': 'Hihi... nahihiya ako 😳',
    'sadMsg': 'Malungkot ako... 🥺',
    'hungryMsg': 'Gutom na ako... 🍽️',
    'feed': '🍓 Pakainin',
    'play': '🎾 Laro',
    'sleep': '🌙 Tulog',
    'wakeBtn': '☀️ Gisingin',
    'settings': 'Settings',
    'language': 'Wika',
  },
};

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  Lang lang = Lang.en;
  double fullness = 70, energy = 80, joy = 70;
  bool sleeping = false;
  Face? temp;
  String msgKey = 'hi';
  int pokes = 0;
  SharedPreferences? prefs;
  Timer? tick, tempTimer, pokeTimer;
  late final AnimationController idle =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();
  late final AnimationController jump = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600));

  String t(String k) => strings[lang]![k]!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    tick = Timer.periodic(const Duration(seconds: 2), (_) => _decay());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tick?.cancel();
    tempTimer?.cancel();
    pokeTimer?.cancel();
    idle.dispose();
    jump.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _save();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    prefs = p;
    if (!mounted) return;
    setState(() {
      fullness = p.getDouble('fullness') ?? 70;
      energy = p.getDouble('energy') ?? 80;
      joy = p.getDouble('joy') ?? 70;
      sleeping = p.getBool('sleeping') ?? false;
      final li = p.getInt('lang') ?? 0;
      lang = Lang.values[li.clamp(0, Lang.values.length - 1)];

      final last = p.getInt('last');
      if (last != null) {
        final mins = (DateTime.now().millisecondsSinceEpoch - last) / 60000.0;
        if (mins > 0) {
          fullness = _c(fullness - min(mins * 0.5, 50));
          if (sleeping) {
            energy = _c(energy + min(mins * 2, 100));
            if (energy >= 100) sleeping = false;
          } else {
            energy = _c(energy - min(mins * 0.3, 40));
            joy = _c(joy - min(mins * 0.4, 50));
          }
        }
      }
    });
  }

  void _save() {
    final p = prefs;
    if (p == null) return;
    p.setDouble('fullness', fullness);
    p.setDouble('energy', energy);
    p.setDouble('joy', joy);
    p.setBool('sleeping', sleeping);
    p.setInt('lang', lang.index);
    p.setInt('last', DateTime.now().millisecondsSinceEpoch);
  }

  double _c(double v) => v.clamp(0, 100).toDouble();

  void _decay() {
    setState(() {
      fullness = _c(fullness - (sleeping ? 0.5 : 1));
      if (sleeping) {
        energy = _c(energy + 4);
        if (energy >= 100) {
          sleeping = false;
          msgKey = 'wake';
        }
      } else {
        energy = _c(energy - 0.6);
        joy = _c(joy - 0.8);
      }
    });
    _save();
  }

  void _show(Face f, String key, {int ms = 1500}) {
    temp = f;
    msgKey = key;
    tempTimer?.cancel();
    tempTimer = Timer(Duration(milliseconds: ms), () {
      if (mounted) setState(() => temp = null);
    });
  }

  void feed() {
    if (sleeping) return setState(() => msgKey = 'sleepingNow');
    Sfx.play(Snd.feed);
    setState(() {
      fullness = _c(fullness + 25);
      energy = _c(energy + 15);
      joy = _c(joy + 5);
      _show(Face.happy, 'yum');
    });
    jump.forward(from: 0);
    _save();
  }

  void play() {
    if (sleeping) return setState(() => msgKey = 'sleepingNow');
    if (energy < 10) return setState(() => msgKey = 'tired');
    Sfx.play(Snd.play);
    setState(() {
      joy = _c(joy + 20);
      energy = _c(energy - 10);
      fullness = _c(fullness - 5);
      _show(Face.happy, 'playMsg');
    });
    jump.forward(from: 0);
    _save();
  }

  void toggleSleep() {
    Sfx.play(sleeping ? Snd.wake : Snd.sleep);
    setState(() {
      sleeping = !sleeping;
      temp = null;
      msgKey = sleeping ? 'goodnight' : 'wake';
    });
    _save();
  }

  void poke() {
    if (sleeping) return;
    pokes++;
    pokeTimer?.cancel();
    pokeTimer = Timer(const Duration(seconds: 3), () => pokes = 0);
    setState(() {
      if (pokes >= 7) {
        joy = _c(joy - 3);
        Sfx.play(Snd.angry);
        _show(Face.angry, 'angry', ms: 2500);
      } else if (pokes >= 4) {
        Sfx.play(Snd.annoyed);
        _show(Face.annoyed, 'annoyed', ms: 2000);
      } else {
        Sfx.play(Snd.poke);
        if (fullness < 25) {
          _show(Face.hungry, 'hungryMsg', ms: 1500);
        } else if (energy < 20 || joy < 25) {
          _show(Face.sad, 'sadMsg', ms: 1500);
        } else {
          _show(Face.curious, 'curious', ms: 1200);
        }
      }
    });
  }

  void pet() {
    if (sleeping) return;
    Sfx.play(Snd.shy);
    setState(() {
      joy = _c(joy + 3);
      _show(Face.shy, 'shy', ms: 2500);
    });
    _save();
  }

  void openSettings() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('⚙️ ${t('settings')}',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(t('language'),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                RadioGroup<Lang>(
                  groupValue: lang,
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => lang = v);
                    setSheet(() {});
                    _save();
                  },
                  child: Column(
                    children: [
                      for (final l in Lang.values)
                        RadioListTile<Lang>(
                          value: l,
                          title: Text(langNames[l]!),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool get loggedIn => FirebaseAuth.instance.currentUser != null;
  bool get isAdmin =>
      (FirebaseAuth.instance.currentUser?.email ?? '').toLowerCase() ==
      adminEmail;

  Future<void> openFeature(String which) async {
    if (FirebaseAuth.instance.currentUser == null) {
      final ok = await Navigator.push<bool>(
          context, MaterialPageRoute(builder: (_) => AuthPage(lang: lang)));
      if (!mounted) return;
      setState(() {});
      if (ok != true) return;
    }
    if (!mounted) return;
    if (which == 'voice') {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tx(
              lang,
              'Voice chat is coming soon 🎤',
              'ভয়েস চ্যাট শীঘ্রই আসছে 🎤',
              'Malapit na ang voice chat 🎤'))));
      return;
    }
    Widget? page;
    if (which == 'mimi') page = MimiChatPage(lang: lang);
    if (which == 'human') page = HumanChatPage(lang: lang);
    if (which == 'admin' && isAdmin) page = const AdminPage();
    final p = page;
    if (p != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => p));
    }
  }

  Widget featureButtons() {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: [
        OutlinedButton(
            onPressed: () => openFeature('mimi'),
            child: Text(tx(lang, '💬 Chat with MIMI', '💬 MIMI-র সাথে চ্যাট',
                '💬 Chat kay MIMI'))),
        OutlinedButton(
            onPressed: () => openFeature('voice'),
            child: Text(tx(lang, '🎤 Voice with MIMI', '🎤 MIMI-র সাথে ভয়েস',
                '🎤 Voice kay MIMI'))),
        OutlinedButton(
            onPressed: () => openFeature('human'),
            child: Text(isAdmin
                ? tx(lang, '💖 Chat with Fei', '💖 Fei-র সাথে চ্যাট',
                    '💖 Chat kay Fei')
                : tx(lang, '💖 Chat with Al-Amin', '💖 Al-Amin-র সাথে চ্যাট',
                    '💖 Chat kay Al-Amin'))),
        if (isAdmin)
          OutlinedButton(
              onPressed: () => openFeature('admin'),
              child: const Text('🔧 Admin')),
        if (loggedIn)
          TextButton(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                if (mounted) setState(() {});
              },
              child: Text(tx(lang, 'Log out', 'লগআউট', 'Log out'))),
      ],
    );
  }

  Face get face {
    if (sleeping) return Face.sleeping;
    if (temp != null) return temp!;
    if (fullness < 25) return Face.hungry;
    if (energy < 20 || joy < 25) return Face.sad;
    if (joy > 70) return Face.happy;
    return Face.normal;
  }

  Widget mini(String icon, double v, Color color) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(icon, style: const TextStyle(fontSize: 11)),
          const SizedBox(width: 4),
          SizedBox(
            width: 44,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                  value: v / 100,
                  minHeight: 4,
                  color: color,
                  backgroundColor: Colors.white),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Row(children: [
              const SizedBox(width: 48),
              const Expanded(
                child: Text('MIMI ❤️',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFD9446F))),
              ),
              IconButton(
                  onPressed: openSettings,
                  icon: const Icon(Icons.settings, color: Color(0xFFD9446F))),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Text(t(msgKey), style: const TextStyle(fontSize: 16)),
            ),
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                  child: GestureDetector(
                    onTap: poke,
                    onLongPress: pet,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([idle, jump]),
                      builder: (_, __) {
                        final bob = sleeping
                            ? sin(idle.value * 2 * pi) * 2
                            : sin(idle.value * 2 * pi) * 6;
                        final hop = -sin(pi * jump.value) * 60;
                        return Transform.translate(
                          offset: Offset(0, bob + hop),
                          child: CustomPaint(
                              size:
                                  const Size(double.infinity, double.infinity),
                              painter: MimiPainter(face)),
                        );
                      },
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      mini('🍓', fullness, Colors.orange),
                      mini('⚡', energy, Colors.amber),
                      mini('💖', joy, Colors.pinkAccent),
                    ],
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            featureButtons(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FilledButton.tonal(onPressed: feed, child: Text(t('feed'))),
                FilledButton.tonal(onPressed: play, child: Text(t('play'))),
                FilledButton.tonal(
                    onPressed: toggleSleep,
                    child: Text(sleeping ? t('wakeBtn') : t('sleep'))),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}

class MimiPainter extends CustomPainter {
  final Face face;
  MimiPainter(this.face);

  @override
  void paint(Canvas c, Size s) {
    final cx = s.width / 2, cy = s.height / 2;
    final r = min(s.width, s.height) * 0.36;
    const skin = Color(0xFFFFB6D0);

    c.drawOval(
        Rect.fromCenter(
            center: Offset(cx, cy + r * 1.05), width: r * 1.6, height: r * 0.2),
        Paint()..color = Colors.black12);

    final ear = Paint()..color = const Color(0xFFFF8FB8);
    final earIn = Paint()..color = const Color(0xFFFFD0E1);
    for (final d in [-1, 1]) {
      c.drawCircle(Offset(cx + d * r * 0.7, cy - r * 0.8), r * 0.3, ear);
      c.drawCircle(Offset(cx + d * r * 0.7, cy - r * 0.8), r * 0.17, earIn);
    }

    c.drawCircle(Offset(cx, cy), r, Paint()..color = skin);
    c.drawCircle(
        Offset(cx, cy),
        r,
        Paint()
          ..color = const Color(0xFFFF8FB8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);

    Color cheekColor = const Color(0x66FF4F8B);
    double cheekR = 0.16;
    if (face == Face.shy) {
      cheekColor = const Color(0xAAFF4F8B);
      cheekR = 0.21;
    } else if (face == Face.angry) {
      cheekColor = const Color(0x88FF2A2A);
    }
    final cheek = Paint()..color = cheekColor;
    for (final d in [-1, 1]) {
      final cc = Offset(cx + d * r * 0.58, cy + r * 0.22);
      c.drawCircle(cc, r * cheekR, cheek);
      if (face == Face.shy) {
        final sl = Paint()
          ..color = const Color(0xFFFF4F8B)
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round;
        for (final k in [-1, 0, 1]) {
          final b = cc.translate(k * r * 0.07, 0);
          c.drawLine(b.translate(-r * 0.025, r * 0.05),
              b.translate(r * 0.025, -r * 0.05), sl);
        }
      }
    }

    const dark = Color(0xFF4A2B3A);
    final line = Paint()
      ..color = dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = dark;
    final white = Paint()..color = Colors.white;

    for (final d in [-1, 1]) {
      final e = Offset(cx + d * r * 0.38, cy - r * 0.1);
      final rect = Rect.fromCenter(center: e, width: r * 0.3, height: r * 0.22);
      switch (face) {
        case Face.sleeping:
          c.drawArc(rect, 0, pi, false, line);
          break;
        case Face.happy:
          c.drawArc(rect, pi, pi, false, line);
          break;
        case Face.shy:
          c.drawArc(
              Rect.fromCenter(center: e, width: r * 0.22, height: r * 0.16),
              pi,
              pi,
              false,
              line);
          break;
        case Face.annoyed:
          c.drawCircle(e, r * 0.09, fill);
          c.drawRect(
              Rect.fromLTRB(e.dx - r * 0.16, e.dy - r * 0.14, e.dx + r * 0.16,
                  e.dy - r * 0.02),
              Paint()..color = skin);
          c.drawLine(Offset(e.dx - r * 0.14, e.dy - r * 0.02),
              Offset(e.dx + r * 0.14, e.dy - r * 0.02), line);
          break;
        case Face.angry:
          c.drawCircle(e, r * 0.09, fill);
          c.drawCircle(e.translate(-r * 0.03, -r * 0.03), r * 0.03, white);
          c.drawLine(Offset(e.dx + d * r * 0.17, e.dy - r * 0.22),
              Offset(e.dx - d * r * 0.17, e.dy - r * 0.1), line);
          break;
        default:
          final big = (face == Face.curious && d == 1) ? 0.14 : 0.09;
          c.drawCircle(e, r * big, fill);
          c.drawCircle(e.translate(-r * 0.03, -r * 0.03), r * 0.03, white);
          if (face == Face.sad) {
            c.drawCircle(e.translate(0, r * 0.2), r * 0.04,
                Paint()..color = Colors.lightBlueAccent);
          }
      }
    }

    final m = Offset(cx, cy + r * 0.32);
    switch (face) {
      case Face.happy:
        final p = Path()
          ..addArc(Rect.fromCenter(center: m, width: r * 0.36, height: r * 0.3),
              0, pi)
          ..close();
        c.drawPath(p, Paint()..color = const Color(0xFFD9446F));
        break;
      case Face.sad:
        c.drawArc(
            Rect.fromCenter(
                center: m.translate(0, r * 0.1),
                width: r * 0.26,
                height: r * 0.16),
            pi,
            pi,
            false,
            line);
        break;
      case Face.hungry:
        c.drawOval(
            Rect.fromCenter(center: m, width: r * 0.14, height: r * 0.18),
            Paint()..color = const Color(0xFFD9446F));
        break;
      case Face.curious:
        c.drawCircle(m, r * 0.05, fill);
        break;
      case Face.sleeping:
        c.drawArc(Rect.fromCenter(center: m, width: r * 0.16, height: r * 0.1),
            0, pi, false, line);
        break;
      case Face.annoyed:
        c.drawLine(m.translate(-r * 0.12, r * 0.04),
            m.translate(r * 0.12, r * 0.04), line);
        break;
      case Face.angry:
        c.drawArc(
            Rect.fromCenter(
                center: m.translate(0, r * 0.12),
                width: r * 0.32,
                height: r * 0.2),
            pi,
            pi,
            false,
            line);
        break;
      case Face.shy:
        final w = Rect.fromCenter(
            center: m.translate(-r * 0.05, 0),
            width: r * 0.1,
            height: r * 0.08);
        final w2 = Rect.fromCenter(
            center: m.translate(r * 0.05, 0),
            width: r * 0.1,
            height: r * 0.08);
        c.drawArc(w, 0, pi, false, line);
        c.drawArc(w2, 0, pi, false, line);
        break;
      default:
        c.drawArc(Rect.fromCenter(center: m, width: r * 0.26, height: r * 0.16),
            0, pi, false, line);
    }
  }

  @override
  bool shouldRepaint(covariant MimiPainter old) => true;
}
