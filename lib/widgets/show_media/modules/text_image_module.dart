import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:pulsign_app/model/show_media/config/text_image_model.dart';
import 'package:pulsign_app/utils/font_utils.dart';
import 'package:pulsign_app/utils/html_style_utils.dart';
import 'package:pulsign_app/widgets/show_media/shared/media_split_layout.dart';

class TextImageModule extends StatelessWidget {
  final TextImageModel data;
  final String? imagePath;
  final ImageProvider? imageProvider;
  final VideoController? videoController;

  const TextImageModule({
    super.key,
    required this.data,
    this.imagePath,
    this.imageProvider,
    this.videoController,
  });

  @override
  Widget build(BuildContext context) {
    return MediaSplitLayout(
      content: _buildTextContent(),
      imagePath: imagePath,
      imageProvider: imageProvider,
      videoController: videoController,
      isVideo: data.isVideo,
      mediaOnLeft: data.imagePosition == 'left',
      bgColor: data.bgColor,
    );
  }

  Widget _buildTextContent() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (data.title.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(
                bottom: data.content.isNotEmpty ? 20 : 0,
              ),
              child: Text(
                data.title,
                style: FontUtils.getTextStyle(
                  data.fontFamily,
                  color: data.textColor,
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          if (data.content.isNotEmpty)
            Html(
              data: data.content,
              style: HtmlStyleUtils.buildTextStyles(
                textColor: data.textColor,
                fontSize: 32,
                fontFamily: data.fontFamily,
              ),
            ),
        ],
      ),
    );
  }
}
