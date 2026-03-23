class AppUpdateModel {
  final String version;
  final String description;
  final String downloadUrl;

  AppUpdateModel({
    required this.version,
    required this.description,
    required this.downloadUrl,
  });

  factory AppUpdateModel.fromJson(Map<String, dynamic> json) {
    return AppUpdateModel(
      version: json['version'] as String,
      description: json['description'] as String? ?? '',
      downloadUrl: json['downloadUrl'] as String,
    );
  }
}
