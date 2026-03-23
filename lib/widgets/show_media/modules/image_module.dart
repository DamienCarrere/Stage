import 'package:flutter/material.dart';
import 'package:pulsign_app/model/show_media/manifest/playlist_item_model.dart';
import 'package:pulsign_app/service/event_service.dart';

class ImageModule extends StatelessWidget {
  final PlaylistItem item;
  final String? imagePath;
  final ImageProvider? imageProvider;

  const ImageModule({
    super.key,
    required this.item,
    this.imagePath,
    this.imageProvider,
  });

  @override
  Widget build(BuildContext context) {
    if (imageProvider == null) {
      return Container(color: Colors.black);
    }

    return SizedBox.expand(
      child: Image(
        image: imageProvider!,
        fit: BoxFit.fill,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        errorBuilder: (_, error, _) {
          events.error('ImageModule: erreur décodage image: $error');
          return Container(color: Colors.black);
        },
      ),
    );
  }
}
