import 'package:flutter/material.dart';
import 'package:pulsign_app/model/show_media/config/menu/menu_data_model.dart';
import 'package:pulsign_app/theme/theme.dart';

class MenuModel {
  final String title;
  final int columns;
  final int rows;
  final List<MenuDataModel> data;

  // Titre: soit icône, soit image (pas les deux)
  final String? titleIcon;
  final String? titleImageUrl;

  // Background: soit couleur, soit média (pas les deux)
  final Color? bgColor;
  final String? bgMediaUrl;
  final String? bgMediaType;

  // Police personnalisée
  final String? fontFamily;

  //Couleurs titre et prix
  final Color? titleColor;
  final Color? priceColor;

  MenuModel({
    required this.title,
    required this.columns,
    required this.rows,
    required this.data,
    this.titleIcon,
    this.titleImageUrl,
    this.bgColor,
    this.bgMediaUrl,
    this.bgMediaType,
    this.fontFamily,
    this.titleColor,
    this.priceColor,
  });

  bool get hasTitleImage => titleImageUrl != null;
  bool get hasBgMedia => bgMediaUrl != null;
  bool get isBgVideo => bgMediaType == 'video';

  factory MenuModel.fromJson(Map<String, dynamic>? json) {
    final bgColorStr = json?['menu_bg_color'] as String?;
    final titleColorStr = json?['menu_title_color'] as String?;
    final priceColorStr = json?['menu_price_color'] as String?;

    return MenuModel(
      title: json?['menu_title'] as String? ?? '',
      columns: json?['menu_columns'] as int,
      rows: json?['menu_rows'] as int,
      data:
          (json?['menu_data'] as List<dynamic>?)
              ?.map((e) => MenuDataModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      titleIcon: json?['menu_title_icon'] as String?,
      titleImageUrl: json?['menu_title_image_url'] as String?,
      bgColor: bgColorStr != null ? AppTheme.hexToColor(bgColorStr) : null,
      bgMediaUrl: json?['menu_bg_media_url'] as String?,
      bgMediaType: json?['menu_bg_media_type'] as String?,
      fontFamily: json?['menu_font_family'] as String?,
      titleColor: titleColorStr != null ? AppTheme.hexToColor(titleColorStr) : null,
      priceColor: priceColorStr != null ? AppTheme.hexToColor(priceColorStr) : null,
    );
  }
}
