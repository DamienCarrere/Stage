import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:pulsign_app/model/show_media/config/qr_code_model.dart';
import 'package:pulsign_app/utils/font_utils.dart';
import 'package:pulsign_app/widgets/show_media/shared/media_split_layout.dart';

class QrCodeModule extends StatelessWidget {
  final QrCodeModel data;
  final String? imagePath;
  final ImageProvider? imageProvider;
  final VideoController? videoController;

  const QrCodeModule({
    super.key,
    required this.data,
    this.imagePath,
    this.imageProvider,
    this.videoController,
  });

  @override
  Widget build(BuildContext context) {
    if (data.hasMedia) {
      return MediaSplitLayout(
        content: _buildQrContent(context),
        imagePath: imagePath,
        imageProvider: imageProvider,
        videoController: videoController,
        isVideo: data.isVideo,
        mediaOnLeft: data.mediaPosition == 'left',
      );
    }

    return _buildFullscreen(context);
  }

  Widget _buildQrContent(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final qrSize = size.height * 0.35;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (data.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 30, left: 30, right: 30),
            child: Text(
              data.text,
              style: FontUtils.getTextStyle(
                data.fontFamily,
                color: Colors.black,
                fontSize: 48,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        if (data.qrImage != null)
          SizedBox(
            width: qrSize,
            height: qrSize,
            child: FittedBox(
              fit: BoxFit.contain,
              child: RawImage(image: data.qrImage!),
            ),
          ),
      ],
    );
  }

  Widget _buildFullscreen(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final qrSize = size.height * 0.40;

    return Container(
      color: Colors.white,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (data.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 50, left: 50, right: 50),
              child: Text(
                data.text,
                style: FontUtils.getTextStyle(
                  data.fontFamily,
                  color: Colors.black,
                  fontSize: 64,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          if (data.qrImage != null)
            SizedBox(
              width: qrSize,
              height: qrSize,
              child: FittedBox(
                fit: BoxFit.contain,
                child: RawImage(image: data.qrImage!),
              ),
            ),
        ],
      ),
    );
  }
}
