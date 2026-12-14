import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

void main() => runApp(const MimiApp());

class MimiApp extends StatelessWidget {
  const MimiApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'MIMI',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: const Color(0xFFFF6FA5),
          scaffoldBackgroundColor: const Color(0xFFFFF0F6),
        ),
        home: const HomePage(),
      );
}

enum Face { normal, happy, sleeping, sad, hungry, curious }

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  double fullness = 70, energy = 80, joy = 70;
  bool sleeping = false;
  Face? temp;
  String msg = 'হাই! আমি MIMI 🌸';
  Timer? tick, tempTimer;
  late final AnimationController idle =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();
  late final AnimationController jump =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 600));

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 2), (_) => _decay());
  }

  @override
  void dispose() {
    tick?.cancel();
    tempTimer?.cancel();
    idle.dispose();
    jump.dispose();
    super.dispose();
  }

  double _c(double v) => v.clamp(0, 100).toDouble();

  void _decay() {
    setState(() {
      fullness = _c(fullness - (sleeping ? 0.5 : 1));
      if (sleeping) {
        energy = _c(energy + 4);
        if (energy >= 100) {
          sleeping = false;
          msg = 'ঘুম থেকে উঠলাম! ☀️';
        }
      } else {
        energy = _c(energy - 0.6);
        joy = _c(joy - 0.8);
      }
    });
  }

  void _show(Face f, String m, {int ms = 1500}) {
    temp = f;
    msg = m;
    tempTimer?.cancel();
    tempTimer = Timer(Duration(milliseconds: ms), () {
      if (mounted) setState(() => temp = null);
    });
  }

  void feed() {
    if (sleeping) return setState(() => msg = 'শশশ... MIMI ঘুমাচ্ছে 💤');
    setState(() {
      fullness = _c(fullness + 25);
      joy = _c(joy + 5);
      _show(Face.happy, 'ইয়াম ইয়াম! 🍓');
    });
    jump.forward(from: 0);
  }

  void play() {
    if (sleeping) return setState(() => msg = 'শশশ... MIMI ঘুমাচ্ছে 💤');
    if (energy < 10) return setState(() => msg = 'আমি খুব ক্লান্ত... 😴');
    setState(() {
      joy = _c(joy + 20);
      energy = _c(energy - 10);
      fullness = _c(fullness - 5);
      _show(Face.happy, 'ইয়াহুউ! আরও খেলি! 🎾');
    });
    jump.forward(from: 0);
  }

  void toggleSleep() {
    setState(() {
      sleeping = !sleeping;
      temp = null;
      msg = sleeping ? 'শুভরাত্রি... 💤' : 'ঘুম থেকে উঠলাম! ☀️';
    });
  }

  void poke() {
    if (sleeping) return;
    setState(() => _show(Face.curious, 'উঁ? কী হলো? 👀', ms: 1200));
  }

  Face get face {
    if (sleeping) return Face.sleeping;
    if (temp != null) return temp!;
    if (fullness < 25) return Face.hungry;
    if (energy < 20 || joy < 25) return Face.sad;
    if (joy > 70) return Face.happy;
    return Face.normal;
  }

  Widget bar(String label, double v, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 90, child: Text(label)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                  value: v / 100, minHeight: 12, color: color,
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
            const Text('MIMI ❤️',
                style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFD9446F))),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Text(msg, style: const TextStyle(fontSize: 16)),
            ),
            Expanded(
              child: GestureDetector(
                onTap: poke,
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
                          size: const Size(double.infinity, double.infinity),
                          painter: MimiPainter(face)),
                    );
                  },
                ),
              ),
            ),
            bar('🍓 পেট', fullness, Colors.orange),
            bar('⚡ শক্তি', energy, Colors.amber),
            bar('💖 আনন্দ', joy, Colors.pinkAccent),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FilledButton.tonal(onPressed: feed, child: const Text('🍓 খাওয়াও')),
                FilledButton.tonal(onPressed: play, child: const Text('🎾 খেলো')),
                FilledButton.tonal(
                    onPressed: toggleSleep,
                    child: Text(sleeping ? '☀️ জাগাও' : '🌙 ঘুমাও')),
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

    c.drawOval(
        Rect.fromCenter(center: Offset(cx, cy + r * 1.05), width: r * 1.6, height: r * 0.2),
        Paint()..color = Colors.black12);

    final ear = Paint()..color = const Color(0xFFFF8FB8);
    final earIn = Paint()..color = const Color(0xFFFFD0E1);
    for (final d in [-1, 1]) {
      c.drawCircle(Offset(cx + d * r * 0.7, cy - r * 0.8), r * 0.3, ear);
      c.drawCircle(Offset(cx + d * r * 0.7, cy - r * 0.8), r * 0.17, earIn);
    }

    c.drawCircle(Offset(cx, cy), r, Paint()..color = const Color(0xFFFFB6D0));
    c.drawCircle(
        Offset(cx, cy),
        r,
        Paint()
          ..color = const Color(0xFFFF8FB8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);

    final cheek = Paint()..color = const Color(0x66FF4F8B);
    for (final d in [-1, 1]) {
      c.drawCircle(Offset(cx + d * r * 0.58, cy + r * 0.22), r * 0.16, cheek);
    }

    final dark = const Color(0xFF4A2B3A);
    final line = Paint()
      ..color = dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = dark;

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
        default:
          final big = (face == Face.curious && d == 1) ? 0.14 : 0.09;
          c.drawCircle(e, r * big, fill);
          c.drawCircle(e.translate(-r * 0.03, -r * 0.03), r * 0.03,
              Paint()..color = Colors.white);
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
          ..addArc(Rect.fromCenter(center: m, width: r * 0.36, height: r * 0.3), 0, pi)
          ..close();
        c.drawPath(p, Paint()..color = const Color(0xFFD9446F));
        break;
      case Face.sad:
        c.drawArc(
            Rect.fromCenter(center: m.translate(0, r * 0.1), width: r * 0.26, height: r * 0.16),
            pi, pi, false, line);
        break;
      case Face.hungry:
        c.drawOval(Rect.fromCenter(center: m, width: r * 0.14, height: r * 0.18),
            Paint()..color = const Color(0xFFD9446F));
        break;
      case Face.curious:
        c.drawCircle(m, r * 0.05, fill);
        break;
      case Face.sleeping:
        c.drawArc(Rect.fromCenter(center: m, width: r * 0.16, height: r * 0.1), 0, pi, false, line);
        break;
      default:
        c.drawArc(Rect.fromCenter(center: m, width: r * 0.26, height: r * 0.16), 0, pi, false, line);
    }
  }

  @override
  bool shouldRepaint(covariant MimiPainter old) => true;
}
