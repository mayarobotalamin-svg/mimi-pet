import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'presence.dart';
import 'ringtone.dart';

final GlobalKey<NavigatorState> callNavKey = GlobalKey<NavigatorState>();

DocumentReference<Map<String, dynamic>> get _callRef =>
    FirebaseFirestore.instance.collection('calls').doc('main');

String _nameOf(String role) => role == 'admin' ? 'Al-Amin 💖' : 'Fei 💖';

class CallService {
  static StreamSubscription? _sub;
  static bool busy = false;

  static void init() {
    FirebaseAuth.instance.authStateChanges().listen((u) {
      _sub?.cancel();
      final role = roleOf(u);
      if (role == null) return;
      _sub = _callRef.snapshots().listen((s) {
        final d = s.data();
        if (d == null || busy) return;
        if (d['state'] != 'ringing' || d['from'] == role) return;
        final ts = (d['ts'] as Timestamp?)?.toDate();
        if (ts == null || DateTime.now().difference(ts).inSeconds > 60) return;
        final nav = callNavKey.currentState;
        if (nav == null) return;
        busy = true;
        nav
            .push(MaterialPageRoute(
                builder: (_) => IncomingCallPage(
                    role: role, type: '${d['type']}', from: '${d['from']}')))
            .whenComplete(() => busy = false);
      }, onError: (_) {});
    });
  }

  static void start(BuildContext context, String type) {
    final role = roleOf(FirebaseAuth.instance.currentUser);
    if (role == null || busy) return;
    busy = true;
    Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => CallPage(role: role, caller: true, type: type)))
        .whenComplete(() => busy = false);
  }
}

// ---------------- ইনকামিং কল ----------------
class IncomingCallPage extends StatefulWidget {
  final String role, type, from;
  const IncomingCallPage(
      {super.key, required this.role, required this.type, required this.from});
  @override
  State<IncomingCallPage> createState() => _IncomingCallPageState();
}

class _IncomingCallPageState extends State<IncomingCallPage> {
  Timer? timeout;
  StreamSubscription? sub;
  bool accepted = false, closed = false;

  @override
  void initState() {
    super.initState();
    Ringtone.startIncoming();
    timeout = Timer(const Duration(seconds: 45), _close);
    sub = _callRef.snapshots().listen((s) {
      if (s.data()?['state'] != 'ringing') _close();
    });
  }

  @override
  void dispose() {
    Ringtone.stop();
    timeout?.cancel();
    sub?.cancel();
    super.dispose();
  }

  void _close() {
    if (accepted || closed || !mounted) return;
    closed = true;
    Navigator.of(context).pop();
  }

  void _accept() {
    if (closed) return;
    accepted = true;
    Ringtone.stop();
    Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) =>
                CallPage(role: widget.role, caller: false, type: widget.type)));
  }

  Future<void> _decline() async {
    if (closed) return;
    closed = true;
    try {
      await _callRef.update({'state': 'declined'});
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.type == 'video';
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFD9446F),
        body: SafeArea(
          child: Column(children: [
            const Spacer(),
            Text(video ? '🎥' : '📞', style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text(_nameOf(widget.from),
                style: const TextStyle(
                    color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(video ? 'Incoming video call...' : 'Incoming voice call...',
                style: const TextStyle(color: Colors.white70, fontSize: 16)),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _roundBtn(Icons.call_end, Colors.red, _decline),
                _roundBtn(video ? Icons.videocam : Icons.call, Colors.green, _accept),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

Widget _roundBtn(IconData icon, Color color, VoidCallback onTap, {bool active = true}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      width: 62,
      height: 62,
      decoration: BoxDecoration(
          color: active ? color : Colors.white24, shape: BoxShape.circle),
      child: Icon(icon, color: Colors.white, size: 30),
    ),
  );
}

// ---------------- কল স্ক্রিন ----------------
class CallPage extends StatefulWidget {
  final String role, type;
  final bool caller;
  const CallPage({super.key, required this.role, required this.caller, required this.type});
  @override
  State<CallPage> createState() => _CallPageState();
}

class _CallPageState extends State<CallPage> {
  final _localR = RTCVideoRenderer();
  final _remoteR = RTCVideoRenderer();
  RTCPeerConnection? _pc;
  MediaStream? _stream;
  StreamSubscription? _callSub, _candSub;
  Timer? _tick, _ringTimeout;
  String status = 'Connecting...';
  bool muted = false, camOff = false, speaker = false;
  bool closed = false, remoteSet = false, connected = false;
  int secs = 0;
  final List<RTCIceCandidate> pending = [];

  bool get video => widget.type == 'video';
  String get otherRole => widget.role == 'admin' ? 'fei' : 'admin';

  @override
  void initState() {
    super.initState();
    speaker = video;
    _start();
  }

  @override
  void dispose() {
    Ringtone.stop();
    _tick?.cancel();
    _ringTimeout?.cancel();
    _callSub?.cancel();
    _candSub?.cancel();
    _localR.dispose();
    _remoteR.dispose();
    super.dispose();
  }

  Future<void> _sendCand(RTCIceCandidate c) async {
    try {
      await _callRef.collection('cands').add({'from': widget.role, 'c': c.toMap()});
    } catch (_) {}
  }

  Future<void> _start() async {
    try {
      await _localR.initialize();
      await _remoteR.initialize();

      if (widget.caller) {
        final old = await _callRef.collection('cands').get();
        for (final d in old.docs) {
          await d.reference.delete();
        }
      }

      _stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': video ? {'facingMode': 'user'} : false,
      });
      _localR.srcObject = _stream;

      _pc = await createPeerConnection({
        'iceServers': [
          {
            'urls': [
              'stun:stun.l.google.com:19302',
              'stun:stun1.l.google.com:19302',
            ]
          },
        ],
        'sdpSemantics': 'unified-plan',
      });

      for (final t in _stream!.getTracks()) {
        await _pc!.addTrack(t, _stream!);
      }

      _pc!.onTrack = (e) {
        if (e.streams.isNotEmpty) {
          _remoteR.srcObject = e.streams[0];
          if (mounted) setState(() {});
        }
      };
      _pc!.onIceCandidate = (c) {
        if (c.candidate == null) return;
        _sendCand(c);
      };
      _pc!.onConnectionState = (s) {
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _onConnected();
        } else if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _end(msg: 'Connection failed');
        }
      };

      try {
        await Helper.setSpeakerphoneOn(speaker);
      } catch (_) {}

      _candSub = _callRef.collection('cands').snapshots().listen((s) {
        for (final ch in s.docChanges) {
          if (ch.type != DocumentChangeType.added) continue;
          final d = ch.doc.data();
          if (d == null || d['from'] == widget.role) continue;
          final m = Map<String, dynamic>.from(d['c'] as Map);
          final cand = RTCIceCandidate(
              m['candidate'] as String?, m['sdpMid'] as String?, m['sdpMLineIndex'] as int?);
          if (remoteSet) {
            _pc?.addCandidate(cand);
          } else {
            pending.add(cand);
          }
        }
      });

      if (widget.caller) {
        final offer = await _pc!.createOffer({
          'offerToReceiveAudio': true,
          'offerToReceiveVideo': video,
        });
        await _pc!.setLocalDescription(offer);
        await _callRef.set({
          'from': widget.role,
          'type': widget.type,
          'state': 'ringing',
          'offer': {'sdp': offer.sdp, 'type': offer.type},
          'ts': FieldValue.serverTimestamp(),
        });
        if (mounted) setState(() => status = 'Ringing...');
        Ringtone.startRingback();
        _ringTimeout = Timer(const Duration(seconds: 45), () {
          if (!connected) _end(msg: 'No answer');
        });
        _callSub = _callRef.snapshots().listen(_onCallDoc);
      } else {
        final snap = await _callRef.get();
        final off = snap.data()?['offer'] as Map?;
        if (off == null) {
          _end(msg: 'Call not available', notify: false);
          return;
        }
        await _pc!.setRemoteDescription(
            RTCSessionDescription(off['sdp'] as String?, off['type'] as String?));
        remoteSet = true;
        for (final c in pending) {
          await _pc!.addCandidate(c);
        }
        pending.clear();
        final ans = await _pc!.createAnswer({
          'offerToReceiveAudio': true,
          'offerToReceiveVideo': video,
        });
        await _pc!.setLocalDescription(ans);
        await _callRef.update({
          'answer': {'sdp': ans.sdp, 'type': ans.type},
          'state': 'accepted',
        });
        _callSub = _callRef.snapshots().listen(_onCallDoc);
      }
    } catch (e) {
      _end(msg: 'Call error: $e');
    }
  }

  Future<void> _onCallDoc(DocumentSnapshot<Map<String, dynamic>> s) async {
    final d = s.data();
    if (d == null || closed) return;
    final st = d['state'];
    if (st == 'ended' || st == 'declined') {
      _end(msg: st == 'declined' ? 'Call declined' : 'Call ended', notify: false);
      return;
    }
    if (widget.caller && !remoteSet && d['answer'] != null) {
      final a = Map<String, dynamic>.from(d['answer'] as Map);
      remoteSet = true;
      try {
        await _pc!.setRemoteDescription(
            RTCSessionDescription(a['sdp'] as String?, a['type'] as String?));
        for (final c in pending) {
          await _pc!.addCandidate(c);
        }
        pending.clear();
        _ringTimeout?.cancel();
        Ringtone.stop();
        if (mounted) setState(() => status = 'Connecting...');
      } catch (e) {
        _end(msg: 'Call error: $e');
      }
    }
  }

  void _onConnected() {
    Ringtone.stop();
    if (connected || closed) return;
    connected = true;
    _ringTimeout?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => secs++);
    });
    if (mounted) setState(() => status = 'Connected');
  }

  Future<void> _end({String? msg, bool notify = true}) async {
    Ringtone.stop();
    if (closed) return;
    closed = true;
    _tick?.cancel();
    _ringTimeout?.cancel();
    _callSub?.cancel();
    _candSub?.cancel();
    if (notify) {
      try {
        await _callRef.update({'state': 'ended'});
      } catch (_) {}
    }
    try {
      for (final t in _stream?.getTracks() ?? <MediaStreamTrack>[]) {
        await t.stop();
      }
      await _stream?.dispose();
    } catch (_) {}
    try {
      await _pc?.close();
    } catch (_) {}
    _localR.srcObject = null;
    _remoteR.srcObject = null;
    if (!mounted) return;
    if (msg != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
    Navigator.of(context).pop();
  }

  void _toggleMute() {
    setState(() => muted = !muted);
    for (final t in _stream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = !muted;
    }
  }

  void _toggleCam() {
    setState(() => camOff = !camOff);
    for (final t in _stream?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = !camOff;
    }
  }

  void _flipCam() {
    final v = _stream?.getVideoTracks() ?? <MediaStreamTrack>[];
    if (v.isNotEmpty) Helper.switchCamera(v.first);
  }

  Future<void> _toggleSpeaker() async {
    setState(() => speaker = !speaker);
    try {
      await Helper.setSpeakerphoneOn(speaker);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final m = secs ~/ 60, s = secs % 60;
    final timer = '$m:${s.toString().padLeft(2, '0')}';
    final showCenter = !video || !connected;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _end();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF2B1B24),
        body: SafeArea(
          child: Stack(children: [
            if (video)
              Positioned.fill(
                child: RTCVideoView(_remoteR,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
              ),
            if (video && !camOff)
              Positioned(
                right: 16,
                top: 16,
                width: 110,
                height: 150,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: RTCVideoView(_localR,
                      mirror: true,
                      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
                ),
              ),
            if (video && connected)
              Positioned(
                left: 16,
                top: 16,
                child: Text(timer,
                    style: const TextStyle(color: Colors.white, fontSize: 16)),
              ),
            if (showCenter)
              Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('🌸', style: TextStyle(fontSize: 64)),
                  const SizedBox(height: 12),
                  Text(_nameOf(otherRole),
                      style: const TextStyle(
                          color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(connected ? timer : status,
                      style: const TextStyle(color: Colors.white70, fontSize: 16)),
                ]),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 32,
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _roundBtn(muted ? Icons.mic_off : Icons.mic, Colors.white24, _toggleMute,
                    active: !muted),
                if (video)
                  _roundBtn(camOff ? Icons.videocam_off : Icons.videocam, Colors.white24,
                      _toggleCam,
                      active: !camOff),
                if (video) _roundBtn(Icons.cameraswitch, Colors.white24, _flipCam),
                _roundBtn(speaker ? Icons.volume_up : Icons.volume_down, Colors.white24,
                    _toggleSpeaker,
                    active: speaker),
                _roundBtn(Icons.call_end, Colors.red, () => _end()),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
