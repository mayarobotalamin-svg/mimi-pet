import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

class SongPlayerPage extends StatefulWidget {
  final String videoId;
  final String title;
  const SongPlayerPage({super.key, required this.videoId, required this.title});
  @override
  State<SongPlayerPage> createState() => _SongPlayerPageState();
}

class _SongPlayerPageState extends State<SongPlayerPage> {
  late final YoutubePlayerController yt = YoutubePlayerController.fromVideoId(
    videoId: widget.videoId,
    autoPlay: true,
    params: const YoutubePlayerParams(
      showControls: true,
      showFullscreenButton: false,
      mute: false,
      origin: 'https://www.youtube-nocookie.com',
    ),
  );
  bool landscape = false;

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    yt.close();
    super.dispose();
  }

  void _rotate() {
    setState(() => landscape = !landscape);
    if (landscape) {
      SystemChrome.setPreferredOrientations(
          [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations(
          [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(children: [
          Center(
            child: LayoutBuilder(builder: (ctx, box) {
              final w = box.maxWidth < box.maxHeight * 16 / 9
                  ? box.maxWidth
                  : box.maxHeight * 16 / 9;
              return SizedBox(
                width: w,
                height: w * 9 / 16,
                child: YoutubePlayer(controller: yt, aspectRatio: 16 / 9),
              );
            }),
          ),
          Positioned(
            top: 4,
            left: 4,
            right: 4,
            child: Row(children: [
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
              Expanded(
                child: Text('🎵 ${widget.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 16)),
              ),
              IconButton(
                icon: Icon(landscape ? Icons.screen_rotation_alt : Icons.screen_rotation,
                    color: Colors.white),
                onPressed: _rotate,
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
