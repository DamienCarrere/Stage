import 'dart:ui' as ui;

class QrCodeModel {
  final String text;
  final String data;
  final String? mediaPosition; // null = fullscreen, "left" ou "right"
  final bool isVideo;
  ui.Image? qrImage;
  final String? fontFamily;

  QrCodeModel({
    required this.text,
    required this.data,
    this.mediaPosition,
    this.isVideo = false,
    this.qrImage,
    this.fontFamily,
  });

  bool get hasMedia => mediaPosition != null;

  factory QrCodeModel.fromJson(Map<String, dynamic>? json) {
    return QrCodeModel(
      text: json?['qr_text'] as String? ?? '',
      data: json?['qr_data'] as String? ?? '',
      mediaPosition: json?['qr_image_position'] as String?,
      isVideo: json?['qr_image_type'] == 'video',
      fontFamily: json?['qr_font_family'] as String?,
    );
  }
}
