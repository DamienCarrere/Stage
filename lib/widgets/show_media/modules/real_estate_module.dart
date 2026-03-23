import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:pulsign_app/model/show_media/config/real_estate_model.dart';
import 'package:pulsign_app/utils/font_utils.dart';
import 'package:pulsign_app/utils/html_style_utils.dart';
import 'package:pulsign_app/widgets/show_media/shared/badge_widget.dart';
import 'package:pulsign_app/widgets/show_media/shared/media_split_layout.dart';

class RealEstateModule extends StatelessWidget {
  final RealEstateModel data;
  final String? imagePath;
  final ImageProvider? imageProvider;

  const RealEstateModule({
    super.key,
    required this.data,
    this.imagePath,
    this.imageProvider,
  });

  @override
  Widget build(BuildContext context) {
    return MediaSplitLayout(
      content: _buildContent(),
      isVideo: false,
      imagePath: imagePath,
      imageProvider: imageProvider,
      mediaPosition: data.layout.toMediaPosition(),
      bgColor: data.bgColor ?? Colors.black,
    );
  }

  Widget _buildContent() {
    final textStyle = FontUtils.getTextStyle(data.fontFamily);

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Bloc principal (titre, prix, badges) réduit si nécessaire
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (data.title.isNotEmpty)
                  Text(
                    data.title,
                    style: textStyle.copyWith(
                      color: data.titleColor,
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  '${data.propertyTypeLabel} - ${data.location}',
                  style: textStyle.copyWith(
                    color: data.titleColor,
                    fontSize: 42,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),
                if (data.price.isNotEmpty)
                  Text(
                    '${data.price} €',
                    style: textStyle.copyWith(
                      color: data.priceColor,
                      fontSize: 56,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    if (data.surface.isNotEmpty)
                      BadgeWidget(
                        text: '${data.surface} m²',
                        backgroundColor: data.titleColor?.withValues(alpha: 0.15),
                        textColor: data.titleColor,
                        baseStyle: textStyle,
                      ),
                    if (data.rooms.isNotEmpty)
                      BadgeWidget(
                        text: '${data.rooms} pièces',
                        backgroundColor: data.titleColor?.withValues(alpha: 0.15),
                        textColor: data.titleColor,
                        baseStyle: textStyle,
                      ),
                    if (data.bedrooms.isNotEmpty)
                      BadgeWidget(
                        text: '${data.bedrooms} chambres',
                        backgroundColor: data.titleColor?.withValues(alpha: 0.15),
                        textColor: data.titleColor,
                        baseStyle: textStyle,
                      ),
                    if (data.energyClass.isNotEmpty)
                      DPEBadgeWidget(
                        energyClass: data.energyClass,
                        textColor: data.titleColor,
                        baseStyle: textStyle,
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Description multilignes hors du FittedBox
          if (data.description != null && data.description!.isNotEmpty) ...[
            const SizedBox(height: 24),
            Html(
              data: data.description!,
              style: HtmlStyleUtils.buildSimpleStyles(
                textColor: data.titleColor,
                fontSize: 24,
                fontFamily: data.fontFamily,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
