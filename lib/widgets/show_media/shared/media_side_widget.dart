import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:pulsign_app/service/event_service.dart';

class MediaSideWidget extends StatelessWidget {
  final String? imagePath;
  final ImageProvider? imageProvider;
  final VideoController? videoController;
  final bool isVideo;

  const MediaSideWidget({
    super.key,
    this.imagePath,
    this.imageProvider,
    this.videoController,
    required this.isVideo,
  });

  @override
  Widget build(BuildContext context) {
    if (isVideo) {
      if (videoController == null) {
        return Container(color: Colors.black);
      }
      return ClipRRect(
        child: SizedBox.expand(
          child: Video(
            controller: videoController!,
            fit: BoxFit.cover,
            controls: NoVideoControls,
          ),
        ),
      );
    } else {
      if (imageProvider == null) {
        return Container(color: Colors.black);
      }
      return Image(
        image: imageProvider!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        errorBuilder: (_, error, _) {
          events.error('MediaSideWidget: erreur décodage image: $error');
          return Container(color: Colors.black);
        },
      );
    }
  }
}
