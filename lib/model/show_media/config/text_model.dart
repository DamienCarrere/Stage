import 'package:flutter/material.dart';
import 'package:pulsign_app/theme/theme.dart';

class TextModel {
  final String title;
  final String content;
  final Color bgColor;
  final Color textColor;
  final String? fontFamily;

  TextModel({
    required this.title,
    required this.content,
    required this.bgColor,
    required this.textColor,
    this.fontFamily,
  });

  factory TextModel.fromJson(Map<String, dynamic>? json) {
    return TextModel(
      title: json?['title'] as String? ?? '',
      content: json?['content'] as String? ?? '',
      bgColor: AppTheme.hexToColor(json?['bg_color'] as String? ?? '#1f2937'),
      textColor: AppTheme.hexToColor(
        json?['text_color'] as String? ?? '#ffffff',
      ),
      fontFamily: json?['font_family'] as String?,
    );
  }
}
