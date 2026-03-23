import 'package:flutter/services.dart';

class VideoInfo {
  final int width;
  final int height;
  final int durationUs;

  const VideoInfo({required this.width, required this.height, required this.durationUs});
}

class VideoProcessingService {
  static const _channel = MethodChannel('com.pulsign/video_processing');

  static Future<VideoInfo?> getVideoInfo(String path) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getVideoInfo', {'path': path});
      if (result == null) return null;
      return VideoInfo(
        width: (result['width'] as num).toInt(),
        height: (result['height'] as num).toInt(),
        durationUs: (result['durationUs'] as num).toInt(),
      );
    } on PlatformException {
      return null;
    }
  }

  static Future<bool> cropVideo({
    required String inputPath,
    required String outputPath,
    required int cropX,
    required int cropY,
    required int cropWidth,
    required int cropHeight,
    int? outputWidth,
    int? outputHeight,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>('cropVideo', {
        'inputPath': inputPath,
        'outputPath': outputPath,
        'cropX': cropX,
        'cropY': cropY,
        'cropWidth': cropWidth,
        'cropHeight': cropHeight,
        'outputWidth': outputWidth,
        'outputHeight': outputHeight,
      });
      return result == true;
    } on PlatformException catch (e) {
      throw Exception('Crop natif échoué: ${e.message}');
    }
  }
}
