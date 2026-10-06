import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

class StreamView extends StatefulWidget {
  final String rtspUrl;

  const StreamView({
    super.key,
    required this.rtspUrl,
  });

  @override
  State<StreamView> createState() {
    return _StreamViewState();
  }
}

class _StreamViewState extends State<StreamView> {
  late final Player player;
  late final VideoController controller;

  @override
  void initState() {
    super.initState();

    player = Player();

    controller = VideoController(
      player,
    );

    player.open(
      Media(
        widget.rtspUrl,
      ),
    );
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: Video(
        controller: controller,
      ),
    );
  }
}