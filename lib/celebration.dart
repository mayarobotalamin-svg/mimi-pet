import 'dart:async';
import 'package:flutter/material.dart';
import 'main.dart';

class WinCelebration extends StatefulWidget {
  final String title, subtitle, tapText;
  final VoidCallback onClose;
  const WinCelebration({
    super.key,
    required this.title,
    required this.subtitle,
    required this.tapText,
    required this.onClose,
  });
  @override
  State<WinCelebration> createState() => _WinCelebrationState();
}

class _WinCelebrationState extends State<WinCelebration> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  Timer? t;

  @override
  void initState() {
    super.initState();
    t = Timer(const Duration(seconds: 6), () {
      if (mounted) widget.onClose();
    });
  }

  @override
  void dispose() {
    t?.cancel();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onClose,
      child: Stack(children: [
        Positioned.fill(child: Container(color: Colors.black38)),
        Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: ConfettiPainter(c))),
        ),
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.2, end: 1.0),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              padding: const EdgeInsets.all(24),
              margin: const EdgeInsets.symmetric(horizontal: 32),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('🏆', style: TextStyle(fontSize: 84)),
                const SizedBox(height: 8),
                Text(widget.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFFD9446F))),
                const SizedBox(height: 6),
                Text(widget.subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 10),
                Text(widget.tapText,
                    style: const TextStyle(fontSize: 12, color: Colors.black45)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
