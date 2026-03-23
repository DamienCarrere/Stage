import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:pulsign_app/model/show_media/config/menu/menu_model.dart';
import 'package:pulsign_app/widgets/show_media/modules/menu/menu_base.dart';

class MenuModule extends StatelessWidget {
  final MenuModel data;
  final Map<int, String> iconPaths;
  final Map<int, ImageProvider>? iconProviders;
  final String? titleImagePath;
  final ImageProvider? titleImageProvider;
  final String? bgImagePath;
  final ImageProvider? bgImageProvider;
  final VideoController? bgVideoController;

  const MenuModule({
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

  @override
  Widget build(BuildContext context) {
    return MenuColumn.fromColumns(
      data: data,
      iconPaths: iconPaths,
      iconProviders: iconProviders,
      columns: data.columns,
      titleImagePath: titleImagePath,
      titleImageProvider: titleImageProvider,
      bgImagePath: bgImagePath,
      bgImageProvider: bgImageProvider,
      bgVideoController: bgVideoController,
    );
  }
}
