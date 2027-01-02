import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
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
import 'session_guard.dart';
import 'song_player.dart';
import 'change_password.dart';
import 'privacy_lock.dart';
import 'push_service.dart';
import 'updater.dart';
import 'pwa_install.dart';

// ---- পরীক্ষার সুইচ (পরীক্ষা শেষে আগের অবস্থায় ফিরিয়ে দিন) ----
bool forceBirthday = false; // true করলে জন্মদিনের দৃশ্য দেখা যাবে
bool forceNewYear = false; // true করলে নববর্ষের দৃশ্য দেখা যাবে
Period? forcePeriod = null; // যেমন: Period.night

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptions);
  Presence.init();
  SessionGuard.init();
  CallService.init();
  Notify.init();
  Push.init();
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

enum Period { morning, noon, evening, night }

Period periodOf(int h) {
  if (h >= 5 && h < 11) return Period.morning;
  if (h >= 11 && h < 16) return Period.noon;
  if (h >= 16 && h < 19) return Period.evening;
  return Period.night;
}

String greetKey(Period p) {
  switch (p) {
    case Period.morning:
      return 'greetMorning';
    case Period.noon:
      return 'greetNoon';
    case Period.evening:
      return 'greetEvening';
    case Period.night:
      return 'greetNight';
  }
}

List<Color> bgColors(Period p) {
  switch (p) {
    case Period.morning:
      return const [Color(0xFFFFE0EC), Color(0xFFFFF3D6)];
    case Period.noon:
      return const [Color(0xFFCDEBFF), Color(0xFFFFF0F6)];
    case Period.evening:
      return const [Color(0xFFFF9E80), Color(0xFFFFE0EC)];
    case Period.night:
      return const [Color(0xFF1B1B3A), Color(0xFF4A3466)];
  }
}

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
    'greetMorning': "Good morning! ☀️ Let's have a lovely day!",
    'greetNoon': 'Good afternoon! 🌤️ Have you eaten yet?',
    'greetEvening': 'Good evening! 🌇 What a pretty sunset!',
    'greetNight': "It's night time... 🌙 I'm getting sleepy",
    'sleepyHint': 'Yaaawn... I am sleepy 🥱 Put me to bed?',
    'bday': 'Happy Birthday, Fei! 🎂🎉💖',
    'bdayBtn': '🎂 Play birthday song',
    'ny': 'Happy New Year {y}! 🎆🥳💖',
    'nyBtn': '🎆 Play New Year song',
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
    'greetMorning': 'সুপ্রভাত! ☀️ আজকের দিনটা সুন্দর হোক!',
    'greetNoon': 'শুভ দুপুর! 🌤️ খেয়েছ তো?',
    'greetEvening': 'শুভ সন্ধ্যা! 🌇 সূর্যাস্তটা কী সুন্দর!',
    'greetNight': 'রাত হয়ে গেছে... 🌙 আমার ঘুম পাচ্ছে',
    'sleepyHint': 'আ-আ-আ... ঘুম পাচ্ছে 🥱 আমাকে ঘুম পাড়াবে?',
    'bday': 'শুভ জন্মদিন, Fei! 🎂🎉💖',
    'bdayBtn': '🎂 জন্মদিনের গান বাজাও',
    'ny': 'শুভ নববর্ষ {y}! 🎆🥳💖',
    'nyBtn': '🎆 নতুন বছরের গান বাজাও',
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
    'greetMorning': 'Magandang umaga! ☀️ Sana maganda ang araw mo!',
    'greetNoon': 'Magandang tanghali! 🌤️ Kumain ka na ba?',
    'greetEvening': 'Magandang hapon! 🌇 Ang ganda ng paglubog ng araw!',
    'greetNight': 'Gabi na... 🌙 inaantok na ako',
    'sleepyHint': 'Haaay... inaantok na ako 🥱 Patulugin mo na ako?',
    'bday': 'Maligayang kaarawan, Fei! 🎂🎉💖',
    'bdayBtn': '🎂 I-play ang birthday song',
    'ny': 'Manigong Bagong Taon {y}! 🎆🥳💖',
    'nyBtn': '🎆 I-play ang New Year song',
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
  int _ticks = 0;
  Period? _lastPeriod;
  SharedPreferences? prefs;
  Timer? tick, tempTimer, pokeTimer;
  // অ্যাডমিন প্যানেল থেকে সেট করা শুভেচ্ছার লেখা ও তারিখ (ফোনে জমা থাকে)
  String nyCustom = '', bdCustom = '';
  int nyMonth = 1, nyDay = 1, bdMonth = 5, bdDay = 31;
  late final AnimationController idle =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();
  late final AnimationController jump = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600));
  late final AnimationController confetti =
      AnimationController(vsync: this, duration: const Duration(seconds: 5));

  String t(String k) {
    if (k == 'ny' && nyCustom.isNotEmpty) return nyCustom;
    if (k == 'bday' && bdCustom.isNotEmpty) return bdCustom;
    return strings[lang]![k]!.replaceAll('{y}', '${DateTime.now().year}');
  }

  Period get currentPeriod => forcePeriod ?? periodOf(DateTime.now().hour);

  bool get isBirthday {
    if (forceBirthday) return true;
    final n = DateTime.now();
    return n.month == bdMonth && n.day == bdDay;
  }

  bool get isNewYear {
    if (forceNewYear) return true;
    final n = DateTime.now();
    return n.month == nyMonth && n.day == nyDay;
  }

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
    confetti.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _save();
  }

  // "মাস/দিন" লেখা থেকে সংখ্যা; ভুল বা ফাঁকা হলে ডিফল্ট
  List<int> _parseDate(String s, int dm, int dd) {
    final m = RegExp(r'^(\d{1,2})/(\d{1,2})$').firstMatch(s.trim());
    if (m == null) return [dm, dd];
    final mo = int.parse(m.group(1)!), da = int.parse(m.group(2)!);
    if (mo < 1 || mo > 12 || da < 1 || da > 31) return [dm, dd];
    return [mo, da];
  }

  void _applyGreetings(SharedPreferences p) {
    nyCustom = p.getString('g_nyText') ?? '';
    bdCustom = p.getString('g_bdText') ?? '';
    final a = _parseDate(p.getString('g_nyDate') ?? '', 1, 1);
    final b = _parseDate(p.getString('g_bdDate') ?? '', 5, 31);
    nyMonth = a[0];
    nyDay = a[1];
    bdMonth = b[0];
    bdDay = b[1];
  }

  // লগইন থাকলে অ্যাডমিনের সর্বশেষ শুভেচ্ছা ফোনে জমিয়ে রাখা
  Future<void> _syncGreetings() async {
    final p = prefs ?? await SharedPreferences.getInstance();
    prefs = p;
    if (!loggedIn) return;
    try {
      final s = await FirebaseFirestore.instance.collection('config').doc('mimi').get();
      final d = s.data() ?? {};
      await p.setString('g_nyText', '${d['nyText'] ?? ''}');
      await p.setString('g_nyDate', '${d['nyDate'] ?? ''}');
      await p.setString('g_bdText', '${d['bdayText'] ?? ''}');
      await p.setString('g_bdDate', '${d['bdayDate'] ?? ''}');
      if (!mounted) return;
      setState(() {
        _applyGreetings(p);
        if (isBirthday) {
          msgKey = 'bday';
        } else if (isNewYear) {
          msgKey = 'ny';
        }
      });
      _syncDay();
    } catch (_) {}
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    prefs = p;
    if (!mounted) return;
    setState(() {
      _applyGreetings(p);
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
      _lastPeriod = currentPeriod;
      msgKey = isBirthday ? 'bday' : (isNewYear ? 'ny' : greetKey(currentPeriod));
    });
    _syncDay();
    if (loggedIn) {
      _bdayLink();
      _nyLink();
      _syncGreetings();
    }
    if (isBirthday) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bdayShow());
    } else if (isNewYear) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _nyShow(auto: true));
    }
    // কিছুক্ষণ পর নতুন আপডেট আছে কিনা চুপচাপ দেখা
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) Updater.auto(lang);
    });
  }

  // ---------- বিশেষ দিনের গান (অ্যাডমিন প্যানেলের তালিকা থেকে) ----------
  Future<String?> _linkFor(String prefKey, List<String> words) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    prefs = p;
    if (loggedIn) {
      try {
        final s = await FirebaseFirestore.instance.collection('config').doc('mimi').get();
        final songs = parseSongs((s.data()?['songs'] as String?) ?? '');
        for (final x in songs) {
          final n = x.name.toLowerCase();
          if (words.any((w) => n.contains(w))) {
            await p.setString(prefKey, x.url);
            return x.url;
          }
        }
        await p.remove(prefKey);
        return null;
      } catch (_) {}
    }
    return p.getString(prefKey);
  }

  Future<String?> _bdayLink() => _linkFor('bdayLink', ['birthday']);
  Future<String?> _nyLink() =>
      _linkFor('nyLink', ['new year', 'newyear', 'নতুন বছর', 'নববর্ষ']);

  Future<void> _bdayShow() async {
    final link = await _bdayLink();
    final id = link == null ? null : youtubeId(link);
    if (!mounted) return;
    if (id == null) {
      Sfx.play(Snd.birthday);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => SongPlayerPage(videoId: id, title: 'Happy Birthday 🎂')),
    );
  }

  // auto = অ্যাপ খুললে নিজে থেকে (বছরে একবার), নইলে বাটন চাপলে
  Future<void> _nyShow({bool auto = false}) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    prefs = p;
    final yr = '${DateTime.now().year}';
    if (auto && !forceNewYear && p.getString('nyShown') == yr) return;
    final link = await _nyLink();
    final id = link == null ? null : youtubeId(link);
    if (!mounted) return;
    if (auto) await p.setString('nyShown', yr);
    if (id == null) {
      Sfx.play(Snd.birthday);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => SongPlayerPage(videoId: id, title: 'Happy New Year 🎆')),
    );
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

  void _syncDay() {
    if (isBirthday || isNewYear) {
      if (!confetti.isAnimating) confetti.repeat();
    } else if (confetti.isAnimating) {
      confetti.stop();
    }
  }

  void _decay() {
    _ticks++;
    final p = currentPeriod;
    setState(() {
      fullness = _c(fullness -
          (sleeping ? 0.5 : 1) -
          (!sleeping && p == Period.noon ? 0.4 : 0));
      if (sleeping) {
        energy = _c(energy + 4);
        if (energy >= 100) {
          sleeping = false;
          msgKey = 'wake';
        }
      } else {
        energy = _c(energy - (p == Period.night ? 1.0 : 0.6));
        joy = _c(joy - (p == Period.morning ? 0.6 : 0.8));
      }
      if (p != _lastPeriod) {
        _lastPeriod = p;
        if (!sleeping && !isBirthday && !isNewYear) msgKey = greetKey(p);
      } else if (p == Period.night &&
          !sleeping &&
          energy < 60 &&
          _ticks % 30 == 0 &&
          temp == null) {
        msgKey = 'sleepyHint';
      }
    });
    _syncDay();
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

  Future<void> _logout() async {
    await Push.clearToken();
    await FirebaseAuth.instance.signOut();
    if (mounted) setState(() {});
  }

  void openSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: SingleChildScrollView(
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
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.system_update, color: Color(0xFFD9446F)),
                    title: Text(tx(lang, 'Check for update', 'আপডেট দেখুন',
                        'Tingnan ang update')),
                    subtitle: Text(tx(lang, 'Version $currentBuild', 'ভার্সন $currentBuild',
                        'Bersyon $currentBuild')),
                    onTap: () {
                      Navigator.pop(ctx);
                      Updater.manual(context, lang);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.install_mobile, color: Color(0xFFD9446F)),
                    title: Text(tx(lang, 'Install App', 'ইনস্টল করুন', 'I-install ang App')),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (pwaInstallable) {
                        pwaTriggerInstall();
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(tx(
                                lang,
                                'Already installed, or your browser does not support this yet.',
                                'ইতিমধ্যে ইনস্টল করা আছে, বা আপনার ব্রাউজার এখনো এটা সাপোর্ট করে না।',
                                'Naka-install na, o hindi pa ito suportado ng iyong browser.'))));
                      }
                    },
                  ),
                  if (loggedIn) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.lock_reset, color: Color(0xFFD9446F)),
                      title: Text(tx(lang, 'Change password', 'পাসওয়ার্ড বদলান',
                          'Palitan ang password')),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => ChangePasswordPage(lang: lang)));
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.lock, color: Color(0xFFD9446F)),
                      title: Text(tx(lang, 'Privacy settings', 'প্রাইভেসি সেটিংস',
                          'Privacy settings')),
                      onTap: () {
                        Navigator.pop(ctx);
                        PrivacyLock.openSettings(context, lang);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.logout, color: Colors.red),
                      title: Text(tx(lang, 'Log out', 'লগআউট', 'Log out'),
                          style: const TextStyle(color: Colors.red)),
                      onTap: () {
                        Navigator.pop(ctx);
                        _logout();
                      },
                    ),
                  ],
                ],
              ),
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
      _bdayLink();
      _nyLink();
      _syncGreetings();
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
    if (which == 'human' && await PrivacyLock.isSet()) {
      if (!mounted) return;
      final ok = await PrivacyLock.askUnlock(context, lang);
      if (!ok || !mounted) return;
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

  Widget _ob(String label, VoidCallback onTap, bool night) {
    return OutlinedButton(
      onPressed: onTap,
      style: night
          ? OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white54))
          : null,
      child: Text(label),
    );
  }

  Widget featureButtons(bool night) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: [
        _ob(tx(lang, '💬 Chat with MIMI', '💬 MIMI-র সাথে চ্যাট', '💬 Chat kay MIMI'),
            () => openFeature('mimi'), night),
        _ob(tx(lang, '🎤 Voice with MIMI', '🎤 MIMI-র সাথে ভয়েস', '🎤 Voice kay MIMI'),
            () => openFeature('voice'), night),
        _ob(
            isAdmin
                ? tx(lang, '💖 Chat with Fei', '💖 Fei-র সাথে চ্যাট', '💖 Chat kay Fei')
                : tx(lang, '💖 Chat with Al-Amin', '💖 Al-Amin-র সাথে চ্যাট',
                    '💖 Chat kay Al-Amin'),
            () => openFeature('human'),
            night),
        if (isAdmin) _ob('🔧 Admin', () => openFeature('admin'), night),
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
    final bday = isBirthday;
    final ny = isNewYear && !bday;
    final period = ny ? Period.night : currentPeriod;
    final night = period == Period.night;
    final titleColor = night ? Colors.white : const Color(0xFFD9446F);
    final colors =
        ny ? const [Color(0xFF0B1033), Color(0xFF3B2667)] : bgColors(period);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ),
        ),
        child: Stack(children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: BgPainter(period, idle)),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Row(children: [
                  const SizedBox(width: 48),
                  Expanded(
                    child: Text('MIMI ❤️',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            color: titleColor)),
                  ),
                  IconButton(
                      onPressed: openSettings,
                      icon: Icon(Icons.settings, color: titleColor)),
                ]),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16)),
                  child: Text(t(msgKey),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, color: Colors.black87)),
                ),
                if (bday)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: FilledButton.icon(
                      onPressed: _bdayShow,
                      icon: const Icon(Icons.cake),
                      label: Text(t('bdayBtn')),
                    ),
                  ),
                if (ny)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: FilledButton.icon(
                      onPressed: () => _nyShow(),
                      icon: const Icon(Icons.celebration),
                      label: Text(t('nyBtn')),
                    ),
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
                                  size: const Size(
                                      double.infinity, double.infinity),
                                  painter: MimiPainter(face, party: bday, newYear: ny)),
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
                featureButtons(night),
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
          if (bday)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: ConfettiPainter(confetti)),
              ),
            ),
          if (ny)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: FireworksPainter(confetti)),
              ),
            ),
        ]),
      ),
    );
  }
}

// ---------------- ব্যাকগ্রাউন্ড (সূর্য, মেঘ, চাঁদ, তারা) ----------------
class BgPainter extends CustomPainter {
  final Period period;
  final Animation<double> anim;
  BgPainter(this.period, this.anim) : super(repaint: anim);

  void _cloud(Canvas c, double x, double y, double k, Color col) {
    final p = Paint()..color = col;
    c.drawCircle(Offset(x, y), 14 * k, p);
    c.drawCircle(Offset(x + 16 * k, y - 8 * k), 18 * k, p);
    c.drawCircle(Offset(x + 34 * k, y), 14 * k, p);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x - 14 * k, y, 62 * k, 14 * k), Radius.circular(7 * k)),
        p);
  }

  void _sun(Canvas c, Offset o, double r, Color col) {
    c.drawCircle(o, r * 1.5, Paint()..color = col.withOpacity(0.25));
    c.drawCircle(o, r, Paint()..color = col);
  }

  @override
  void paint(Canvas c, Size s) {
    final t = anim.value;
    final sway = sin(2 * pi * t) * 6;
    switch (period) {
      case Period.morning:
        _sun(c, Offset(s.width * 0.82, s.height * 0.1), 26, const Color(0xFFFFD54F));
        _cloud(c, s.width * 0.1 + sway, s.height * 0.12, 1.0, Colors.white.withOpacity(0.85));
        _cloud(c, s.width * 0.45 - sway, s.height * 0.2, 0.7, Colors.white.withOpacity(0.7));
        break;
      case Period.noon:
        _sun(c, Offset(s.width * 0.5, s.height * 0.08), 30, const Color(0xFFFFEB3B));
        _cloud(c, s.width * 0.08 + sway, s.height * 0.14, 1.1, Colors.white);
        _cloud(c, s.width * 0.62 - sway, s.height * 0.2, 0.8, Colors.white);
        break;
      case Period.evening:
        _sun(c, Offset(s.width * 0.2, s.height * 0.2), 30, const Color(0xFFFF7043));
        _cloud(c, s.width * 0.55 + sway, s.height * 0.12, 1.0, const Color(0xFFFFCCBC).withOpacity(0.85));
        _cloud(c, s.width * 0.7 - sway, s.height * 0.24, 0.6, const Color(0xFFFFCCBC).withOpacity(0.7));
        break;
      case Period.night:
        final rnd = Random(7);
        for (int i = 0; i < 24; i++) {
          final x = rnd.nextDouble() * s.width;
          final y = rnd.nextDouble() * s.height * 0.45;
          final tw = 0.45 + 0.55 * (0.5 + 0.5 * sin(2 * pi * t + i));
          c.drawCircle(Offset(x, y), 1.2 + rnd.nextDouble() * 1.2,
              Paint()..color = Colors.white.withOpacity(tw));
        }
        final mo = Offset(s.width * 0.8, s.height * 0.09);
        final moon = Path()..addOval(Rect.fromCircle(center: mo, radius: 22));
        final cut = Path()
          ..addOval(Rect.fromCircle(center: mo.translate(10, -5), radius: 19));
        c.drawPath(Path.combine(PathOperation.difference, moon, cut),
            Paint()..color = const Color(0xFFFFF3C4));
        break;
    }
  }

  @override
  bool shouldRepaint(covariant BgPainter old) => old.period != period;
}

// ---------------- জন্মদিনের কনফেটি ----------------
class ConfettiPainter extends CustomPainter {
  final Animation<double> anim;
  ConfettiPainter(this.anim) : super(repaint: anim);
  static const cols = [
    Color(0xFFFF4F8B),
    Color(0xFFFFC107),
    Color(0xFF4FC3F7),
    Color(0xFF81C784),
    Color(0xFFBA68C8),
  ];

  @override
  void paint(Canvas c, Size s) {
    final t = anim.value;
    for (int i = 0; i < 36; i++) {
      final x = ((i * 0.6180339) % 1.0) * s.width + sin(2 * pi * (t * 2 + i * 0.13)) * 10;
      final y = ((t + i * 0.0278) % 1.0) * (s.height + 20) - 10;
      c.save();
      c.translate(x, y);
      c.rotate(2 * pi * (t * 3 + i * 0.1));
      c.drawRect(Rect.fromCenter(center: Offset.zero, width: 7, height: 11),
          Paint()..color = cols[i % cols.length]);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(covariant ConfettiPainter old) => false;
}

// ---------------- নববর্ষের আতশবাজি ----------------
class FireworksPainter extends CustomPainter {
  final Animation<double> anim;
  FireworksPainter(this.anim) : super(repaint: anim);
  static const cols = [
    Color(0xFFFF4F8B),
    Color(0xFFFFC107),
    Color(0xFF4FC3F7),
    Color(0xFF81C784),
    Color(0xFFBA68C8),
    Color(0xFFFFFFFF),
  ];

  @override
  void paint(Canvas c, Size s) {
    for (int k = 0; k < 4; k++) {
      final x = anim.value * 2 + k * 0.25;
      final ph = x % 1.0;
      final cycle = x.floor();
      final rnd = Random(k * 17 + cycle * 3);
      final cx = s.width * (0.15 + 0.7 * rnd.nextDouble());
      final cy = s.height * (0.1 + 0.35 * rnd.nextDouble());
      final col = cols[rnd.nextInt(cols.length)];
      final radius = ph * s.width * 0.2;
      final alpha = (1.0 - ph).clamp(0.0, 1.0).toDouble();
      final paint = Paint()
        ..color = col.withOpacity(alpha)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 14; i++) {
        final a = 2 * pi * i / 14;
        final p1 = Offset(cx + cos(a) * radius * 0.7, cy + sin(a) * radius * 0.7);
        final p2 = Offset(cx + cos(a) * radius, cy + sin(a) * radius);
        c.drawLine(p1, p2, paint);
        c.drawCircle(p2, 2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant FireworksPainter old) => false;
}

// ---------------- MIMI ----------------
class MimiPainter extends CustomPainter {
  final Face face;
  final bool party, newYear;
  MimiPainter(this.face, {this.party = false, this.newYear = false});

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

    // জন্মদিনের পার্টি টুপি
    if (party) {
      final base = cy - r * 0.93;
      final hat = Path()
        ..moveTo(cx - r * 0.3, base)
        ..lineTo(cx + r * 0.3, base)
        ..lineTo(cx, cy - r * 1.65)
        ..close();
      c.drawPath(hat, Paint()..color = const Color(0xFFFF4F8B));
      c.drawLine(Offset(cx - r * 0.2, base - r * 0.17),
          Offset(cx + r * 0.2, base - r * 0.17),
          Paint()
            ..color = const Color(0xFFFFC107)
            ..strokeWidth = 5);
      c.drawLine(Offset(cx - r * 0.1, base - r * 0.38),
          Offset(cx + r * 0.1, base - r * 0.38),
          Paint()
            ..color = const Color(0xFF4FC3F7)
            ..strokeWidth = 5);
      c.drawCircle(Offset(cx, cy - r * 1.65), r * 0.08,
          Paint()..color = const Color(0xFFFFC107));
    }

    // নববর্ষের টপ হ্যাট ও বো টাই
    if (newYear) {
      final hatCol = Paint()..color = const Color(0xFF2B2B3A);
      final gold = Paint()..color = const Color(0xFFFFC107);
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(cx - r * 0.3, cy - r * 1.5, cx + r * 0.3, cy - r * 0.93),
              Radius.circular(r * 0.06)),
          hatCol);
      c.drawRect(
          Rect.fromLTRB(cx - r * 0.3, cy - r * 1.12, cx + r * 0.3, cy - r * 0.98), gold);
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset(cx, cy - r * 0.93), width: r * 0.95, height: r * 0.1),
              Radius.circular(r * 0.05)),
          hatCol);
      final by = cy + r * 0.98;
      final red = Paint()..color = const Color(0xFFE53935);
      final bowL = Path()
        ..moveTo(cx, by)
        ..lineTo(cx - r * 0.24, by - r * 0.13)
        ..lineTo(cx - r * 0.24, by + r * 0.13)
        ..close();
      final bowR = Path()
        ..moveTo(cx, by)
        ..lineTo(cx + r * 0.24, by - r * 0.13)
        ..lineTo(cx + r * 0.24, by + r * 0.13)
        ..close();
      c.drawPath(bowL, red);
      c.drawPath(bowR, red);
      c.drawCircle(Offset(cx, by), r * 0.06, Paint()..color = const Color(0xFFB71C1C));
    }
  }

  @override
  bool shouldRepaint(covariant MimiPainter old) => true;
}
