import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:pulsign_app/model/show_media/manifest/playlist_item_model.dart';

class VideoModule extends StatelessWidget {
  final PlaylistItem item;
  final VideoController? controller;

  const VideoModule({super.key, required this.item, this.controller});

  @override
  Widget build(BuildContext context) {
    if (controller == null) {
      return Container(color: Colors.black);
    }

    return SizedBox.expand(
      child: Video(
        controller: controller!,
        fit: BoxFit.cover,
        controls: NoVideoControls,
      ),
    );
  }
}
