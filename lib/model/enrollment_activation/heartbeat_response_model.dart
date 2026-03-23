class HeartbeatResponseModel {
  final String message;

  HeartbeatResponseModel({required this.message});

  factory HeartbeatResponseModel.fromJson(Map<String, dynamic>? json) {
    return HeartbeatResponseModel(
      message: json?['message'] as String? ?? '',
    );
  }
}
