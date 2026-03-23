class ImageAndVideoModel {
  final String mediaId;
  final String mediaUrl;
  final String mediaType;
  final String mediaMimeType;
  final int? mediaWidth;
  final int? mediaHeight;
  final int? mediaDuration;

  ImageAndVideoModel({
    required this.mediaId,
    required this.mediaUrl,
    required this.mediaType,
    required this.mediaMimeType,
    this.mediaWidth,
    this.mediaHeight,
    this.mediaDuration,
  });

  String get filename => Uri.parse(mediaUrl).pathSegments.last;

  factory ImageAndVideoModel.fromJson(Map<String, dynamic> json) {
    return ImageAndVideoModel(
      mediaId: json['media_id'],
      mediaUrl: json['mediaUrl'],
      mediaType: json['mediaType'],
      mediaMimeType: json['mediaMimeType'],
      mediaWidth: json['mediaWidth'],
      mediaHeight: json['mediaHeight'],
      mediaDuration: json['mediaDuration'],
    );
  }
}
