import 'package:flutter/material.dart';
import 'package:pulsign_app/theme/theme.dart';

class MenuDataModel {
  final String title;
  final String? description;
  final String? price;
  final Color? titleColor;
  final Color? descriptionColor;
  final String? iconUrl;

  MenuDataModel({
    required this.title,
    this.description,
    this.price,
    this.titleColor,
    this.descriptionColor,
    this.iconUrl,
  });

  bool get hasIcon => iconUrl != null;

  factory MenuDataModel.fromJson(Map<String, dynamic>? json) {
    final titleColorStr = json?['titleColor'] as String?;
    final descColorStr = json?['descriptionColor'] as String?;

    return MenuDataModel(
      title: json?['title'] as String? ?? '',
      description: json?['description'] as String?,
      price: json?['price'] as String?,
      titleColor: titleColorStr != null ? AppTheme.hexToColor(titleColorStr) : null,
      descriptionColor: descColorStr != null ? AppTheme.hexToColor(descColorStr) : null,
      iconUrl: json?['iconMediaUrl'] as String?,
    );
  }
}
