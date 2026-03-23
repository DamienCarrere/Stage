import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:pulsign_app/model/show_media/config/menu/menu_data_model.dart';
import 'package:pulsign_app/model/show_media/config/menu/menu_model.dart';
import 'package:pulsign_app/utils/font_utils.dart';

class MenuGridConfig {
  final int columns;
  final double titleFontSize;
  final double titleFontSizeMultiline;
  final double priceFontSize;
  final double descriptionFontSize;
  final EdgeInsets itemPadding;
  final double iconSpacing;

  const MenuGridConfig({
    required this.columns,
    required this.titleFontSize,
    required this.titleFontSizeMultiline,
    required this.priceFontSize,
    required this.descriptionFontSize,
    required this.itemPadding,
    required this.iconSpacing,
  });

  static const config1 = MenuGridConfig(
    columns: 1,
    titleFontSize: 30,
    titleFontSizeMultiline: 24,
    priceFontSize: 28,
    descriptionFontSize: 18,
    itemPadding: EdgeInsets.symmetric(horizontal: 200),
    iconSpacing: 10,
  );

  static const config2 = MenuGridConfig(
    columns: 2,
    titleFontSize: 28,
    titleFontSizeMultiline: 22,
    priceFontSize: 26,
    descriptionFontSize: 16,
    itemPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    iconSpacing: 8,
  );

  static const config3 = MenuGridConfig(
    columns: 3,
    titleFontSize: 24,
    titleFontSizeMultiline: 18,
    priceFontSize: 20,
    descriptionFontSize: 14,
    itemPadding: EdgeInsets.symmetric(vertical: 10),
    iconSpacing: 5,
  );

  static const config4 = MenuGridConfig(
    columns: 4,
    titleFontSize: 18,
    titleFontSizeMultiline: 14,
    priceFontSize: 16,
    descriptionFontSize: 12,
    itemPadding: EdgeInsets.zero,
    iconSpacing: 5,
  );

  static MenuGridConfig fromColumns(int columns) => switch (columns) {
    1 => config1,
    2 => config2,
    3 => config3,
    4 => config4,
    _ => config1,
  };
}

abstract class MenuBase extends StatelessWidget {
  final MenuModel data;
  final Map<int, String> iconPaths;
  final Map<int, ImageProvider>? iconProviders;
  final String? titleImagePath;
  final ImageProvider? titleImageProvider;
  final String? bgImagePath;
  final ImageProvider? bgImageProvider;
  final VideoController? bgVideoController;

  const MenuBase({
    super.key,
    required this.data,
    required this.iconPaths,
    this.iconProviders,
    this.titleImagePath,
    this.titleImageProvider,
    this.bgImagePath,
    this.bgImageProvider,
    this.bgVideoController,
  });

  TextStyle getTextStyle({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
  }) {
    return FontUtils.getTextStyle(
      data.fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasVideo = bgVideoController != null;
    final hasBackground = hasVideo || bgImagePath != null;

    // Contenu du menu (header + grille)
    final menuContent = SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          children: [
            buildHeader(),
            const SizedBox(height: 20),
            Expanded(child: buildGrid()),
          ],
        ),
      ),
    );

    // Overlay semi-transparent pour améliorer la lisibilité
    final overlay = Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.black.withValues(alpha: 0.6),
      child: menuContent,
    );

    // Cas sans fond (couleur unie)
    if (!hasBackground) {
      return Container(
        width: double.infinity,
        height: double.infinity,
        color: data.bgColor ?? Colors.white,
        child: menuContent,
      );
    }

    // Cas avec image de fond
    if (!hasVideo && bgImageProvider != null) {
      return Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          image: DecorationImage(
            image: bgImageProvider!,
            fit: BoxFit.cover,
          ),
        ),
        child: overlay,
      );
    }

    // Cas avec vidéo de fond
    return Stack(
      fit: StackFit.expand,
      children: [
        Video(
          controller: bgVideoController!,
          fit: BoxFit.cover,
          controls: NoVideoControls,
        ),
        overlay,
      ],
    );
  }

  Widget buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (data.hasTitleImage && titleImageProvider != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image(
              image: titleImageProvider!,
              height: 50,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
          const SizedBox(width: 15),
        ],
        Text(
          data.title,
          style: getTextStyle(
            fontSize: 50,
            fontWeight: FontWeight.bold,
            color: data.titleColor ?? Colors.black,
          ),
        ),
      ],
    );
  }

  Widget buildGrid();

  Widget buildMenuGrid(MenuGridConfig config) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemHeight =
            (constraints.maxHeight - (data.rows - 1) * 15) / data.rows;
        final itemWidth =
            (constraints.maxWidth - (config.columns - 1) * 15) / config.columns;
        final aspectRatio = itemWidth / itemHeight;

        return GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: config.columns,
            childAspectRatio: aspectRatio,
            crossAxisSpacing: 15,
            mainAxisSpacing: 15,
          ),
          itemCount: data.data.length,
          itemBuilder: (context, index) {
            return buildMenuItem(data.data[index], index, itemHeight, config);
          },
        );
      },
    );
  }

  Widget buildMenuItem(
    MenuDataModel item,
    int index,
    double itemHeight,
    MenuGridConfig config,
  ) {
    final iconProvider = iconProviders?[index];

    return Padding(
      padding: config.itemPadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (item.hasIcon && iconProvider != null) ...[
            SizedBox(
              height: itemHeight,
              width: itemHeight,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image(
                  image: iconProvider,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            ),
            SizedBox(width: config.iconSpacing),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: item.description != null ? 5 : 0),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final textPainter = TextPainter(
                            text: TextSpan(
                              text: item.title,
                              style: TextStyle(
                                fontSize: config.titleFontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            maxLines: 2,
                            textDirection: TextDirection.ltr,
                          )..layout(maxWidth: constraints.maxWidth);

                          final isMultiline =
                              textPainter.computeLineMetrics().length > 1;

                          return Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: getTextStyle(
                              fontSize: isMultiline
                                  ? config.titleFontSizeMultiline
                                  : config.titleFontSize,
                              fontWeight: FontWeight.bold,
                              height: 0.9,
                              color: item.titleColor,
                            ),
                          );
                        },
                      ),
                    ),
                    if (item.price != null) ...[
                      const SizedBox(width: 10),
                      Text(
                        '${item.price}€',
                        style: getTextStyle(
                          fontSize: config.priceFontSize,
                          fontWeight: FontWeight.bold,
                          color:
                              data.priceColor ??
                              const Color.fromARGB(255, 20, 19, 19),
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: item.description != null ? 7 : 0),
                if (item.description != null)
                  Expanded(
                    child: Text(
                      item.description!,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 5,
                      style: getTextStyle(
                        fontSize: config.descriptionFontSize,
                        height: 1.1,
                        color: item.descriptionColor ?? Colors.grey,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Classe unifiée pour les menus avec N colonnes
class MenuColumn extends MenuBase {
  final MenuGridConfig config;

  const MenuColumn({
    super.key,
    required super.data,
    required super.iconPaths,
    super.iconProviders,
    required this.config,
    super.titleImagePath,
    super.titleImageProvider,
    super.bgImagePath,
    super.bgImageProvider,
    super.bgVideoController,
  });

  /// Factory pour créer un MenuColumn à partir du nombre de colonnes
  factory MenuColumn.fromColumns({
    Key? key,
    required MenuModel data,
    required Map<int, String> iconPaths,
    Map<int, ImageProvider>? iconProviders,
    required int columns,
    String? titleImagePath,
    ImageProvider? titleImageProvider,
    String? bgImagePath,
    ImageProvider? bgImageProvider,
    VideoController? bgVideoController,
  }) {
    return MenuColumn(
      key: key,
      data: data,
      iconPaths: iconPaths,
      iconProviders: iconProviders,
      config: MenuGridConfig.fromColumns(columns),
      titleImagePath: titleImagePath,
      titleImageProvider: titleImageProvider,
      bgImagePath: bgImagePath,
      bgImageProvider: bgImageProvider,
      bgVideoController: bgVideoController,
    );
  }

  @override
  Widget buildGrid() => buildMenuGrid(config);
}
