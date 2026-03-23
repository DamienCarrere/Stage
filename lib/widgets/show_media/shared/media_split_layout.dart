import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:pulsign_app/widgets/show_media/shared/media_side_widget.dart';

enum MediaPosition { left, right, top, bottom }

/// Extension pour convertir un layout string en MediaPosition
extension MediaPositionExtension on String {
  MediaPosition toMediaPosition() => switch (this) {
    'image_left' => MediaPosition.left,
    'image_right' => MediaPosition.right,
    'image_top' => MediaPosition.top,
    'image_bottom' => MediaPosition.bottom,
    _ => MediaPosition.left,
  };
}

class MediaSplitLayout extends StatelessWidget {
  final Widget content;
  final String? imagePath;
  final ImageProvider? imageProvider;
  final VideoController? videoController;
  final bool isVideo;
  final bool? mediaOnLeft;
  final MediaPosition? mediaPosition;
  final Color bgColor;

  const MediaSplitLayout({
    super.key,
    required this.content,
    this.imagePath,
    this.imageProvider,
    this.videoController,
    required this.isVideo,
    this.mediaOnLeft,
    this.mediaPosition,
    this.bgColor = Colors.white,
  }) : assert(mediaOnLeft != null || mediaPosition != null);

  MediaPosition get _position {
    if (mediaPosition != null) return mediaPosition!;
    return mediaOnLeft! ? MediaPosition.left : MediaPosition.right;
  }

  @override
  Widget build(BuildContext context) {
    final mediaWidget = Expanded(
      child: MediaSideWidget(
        imagePath: imagePath,
        imageProvider: imageProvider,
        videoController: videoController,
        isVideo: isVideo,
      ),
    );
    final contentWidget = Expanded(child: content);

    final isVertical =
        _position == MediaPosition.top || _position == MediaPosition.bottom;
    final mediaFirst =
        _position == MediaPosition.left || _position == MediaPosition.top;

    final children = mediaFirst
        ? [mediaWidget, contentWidget]
        : [contentWidget, mediaWidget];

    return Container(
      color: bgColor,
      width: double.infinity,
      height: double.infinity,
      child: isVertical ? Column(children: children) : Row(children: children),
    );
  }
}
