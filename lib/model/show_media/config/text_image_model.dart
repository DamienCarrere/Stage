import 'package:flutter/material.dart';
import 'package:pulsign_app/theme/theme.dart';

class TextImageModel {
  final String title;
  final String content;
  final Color bgColor;
  final Color textColor;
  final String imagePosition;
  final bool isVideo;
  final String? fontFamily;

  TextImageModel({
    required this.title,
    required this.content,
    required this.bgColor,
    required this.textColor,
    required this.imagePosition,
    required this.isVideo,
    this.fontFamily,
  });

  factory TextImageModel.fromJson(Map<String, dynamic>? json) {
    return TextImageModel(
      title: json?['title'] as String? ?? '',
      content: json?['content'] as String? ?? '',
      bgColor: AppTheme.hexToColor(json?['bg_color'] as String? ?? '#1f2937'),
      textColor: AppTheme.hexToColor(
        json?['text_color'] as String? ?? '#ffffff',
      ),
      imagePosition: json?['image_position'] as String? ?? 'right',
      isVideo: json?['mediaType'] == 'video',
      fontFamily: json?['font_family'] as String?,
    );
  }
}
