import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';

void showPhoto(BuildContext context, Uint8List bytes) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => _PhotoViewer(bytes: bytes)),
  );
}

class _PhotoViewer extends StatelessWidget {
  final Uint8List bytes;
  const _PhotoViewer({required this.bytes});

  Future<void> _save(BuildContext context) async {
    final m = ScaffoldMessenger.of(context);
    try {
      if (!await Gal.hasAccess()) await Gal.requestAccess();
      await Gal.putImageBytes(bytes);
      m.showSnackBar(const SnackBar(
          content: Text('Saved to gallery ✅ / গ্যালারিতে সেভ হয়েছে')));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Save',
            icon: const Icon(Icons.download),
            onPressed: () => _save(context),
          ),
        ],
      ),
      body: Center(child: InteractiveViewer(child: Image.memory(bytes))),
    );
  }
}

class VoiceBubble extends StatefulWidget {
  final String b64;
  final int secs;
  const VoiceBubble({super.key, required this.b64, required this.secs});
  @override
  State<VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<VoiceBubble> {
  final player = AudioPlayer();
  late final Uint8List bytes = base64Decode(widget.b64);
  bool playing = false;
  Duration pos = Duration.zero;
  StreamSubscription? s1, s2, s3;

  @override
  void initState() {
    super.initState();
    s1 = player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => playing = s == PlayerState.playing);
    });
    s2 = player.onPositionChanged.listen((p) {
      if (mounted) setState(() => pos = p);
    });
    s3 = player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          playing = false;
          pos = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    s1?.cancel();
    s2?.cancel();
    s3?.cancel();
    player.dispose();
    super.dispose();
  }

  Future<void> toggle() async {
    try {
      if (playing) {
        await player.pause();
      } else if (player.state == PlayerState.paused) {
        await player.resume();
      } else {
        await player.play(BytesSource(bytes));
      }
    } catch (_) {}
  }

  String fmt(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final total = widget.secs <= 0 ? 1 : widget.secs;
    final value = (pos.inMilliseconds / (total * 1000)).clamp(0.0, 1.0);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        onTap: toggle,
        child: Container(
          width: 38,
          height: 38,
          decoration: const BoxDecoration(color: Color(0xFFD9446F), shape: BoxShape.circle),
          child: Icon(playing ? Icons.pause : Icons.play_arrow, color: Colors.white),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 110,
        child: LinearProgressIndicator(
          value: value,
          minHeight: 4,
          color: const Color(0xFFD9446F),
          backgroundColor: Colors.black12,
        ),
      ),
      const SizedBox(width: 8),
      Text(fmt(widget.secs), style: const TextStyle(fontSize: 12, color: Colors.black54)),
    ]);
  }
}
