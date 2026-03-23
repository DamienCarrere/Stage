import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:pulsign_app/model/show_media/config/vehicle_ads_model.dart';
import 'package:pulsign_app/utils/font_utils.dart';
import 'package:pulsign_app/utils/html_style_utils.dart';
import 'package:pulsign_app/utils/string_utils.dart';
import 'package:pulsign_app/widgets/show_media/shared/badge_widget.dart';
import 'package:pulsign_app/widgets/show_media/shared/media_split_layout.dart';

class VehicleAdsModule extends StatelessWidget {
  final VehicleAdsModel data;
  final String? imagePath;
  final ImageProvider? imageProvider;

  const VehicleAdsModule({
    super.key,
    required this.data,
    this.imagePath,
    this.imageProvider,
  });

  bool get _isHorizontalLayout =>
      data.layout == 'image_left' || data.layout == 'image_right';

  bool get _hasDescription {
    if (data.description == null || data.description!.isEmpty) return false;
    // Enlever les balises HTML et vérifier s'il reste du contenu
    final stripped = data.description!
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
    return stripped.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    return MediaSplitLayout(
      content: _buildContent(),
      imagePath: imagePath,
      imageProvider: imageProvider,
      isVideo: false,
      mediaPosition: data.layout.toMediaPosition(),
      bgColor: data.bgColor ?? Colors.black,
    );
  }

  Widget _buildContent() {
    // Si layout horizontal et description présente, séparer en 2 zones
    if (_isHorizontalLayout && _hasDescription) {
      return _buildSplitContent();
    }
    return _buildSingleContent(includeDescription: true);
  }

  /// Layout avec description séparée (haut: infos 50%, bas: description 50%)
  Widget _buildSplitContent() {
    return Column(
      children: [
        // Partie haute : contenu principal (50%)
        Expanded(
          child: _buildSingleContent(includeDescription: false),
        ),
        // Partie basse : description (50%)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    child: Html(
                      data: data.description!,
                      style: HtmlStyleUtils.buildSimpleStyles(
                        textColor: data.titleColor,
                        fontSize: 36,
                        fontFamily: data.fontFamily,
                        textAlign: TextAlign.center,
                        lineHeight: 1.1,
                        paragraphSpacing: 0.2,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// Contenu principal (brand, model, year, price, badges)
  Widget _buildSingleContent({
    required bool includeDescription,
    Alignment alignment = Alignment.center,
  }) {
    final textStyle = FontUtils.getTextStyle(data.fontFamily);

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
            // Brand + Model
            Text(
              '${data.brand} ${data.model}',
              style: textStyle.copyWith(
                color: data.titleColor,
                fontSize: 48,
                fontWeight: FontWeight.bold,
              ),
            ),

            // Year
            if (data.year.isNotEmpty)
              Text(
                data.year,
                style: textStyle.copyWith(
                  color: data.titleColor?.withValues(alpha: 0.8),
                  fontSize: 28,
                ),
              ),
            const SizedBox(height: 24),

            // Price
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

            // Badges
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (data.mileage.isNotEmpty)
                  BadgeWidget(
                    text: '${data.mileage} km',
                    backgroundColor: data.titleColor?.withValues(alpha: 0.15),
                    textColor: data.titleColor,
                    baseStyle: textStyle,
                  ),
                if (data.fuel.isNotEmpty)
                  BadgeWidget(
                    text: data.fuel.formatLabel(),
                    backgroundColor: data.titleColor?.withValues(alpha: 0.15),
                    textColor: data.titleColor,
                    baseStyle: textStyle,
                  ),
                if (data.transmission.isNotEmpty)
                  BadgeWidget(
                    text: 'Transmission ${data.transmission}',
                    backgroundColor: data.titleColor?.withValues(alpha: 0.15),
                    textColor: data.titleColor,
                    baseStyle: textStyle,
                  ),
              ],
            ),

            // Description (uniquement si layout vertical ou pas de description séparée)
            if (includeDescription && _hasDescription) ...[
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
        ),
      ),
    );
  }
}
