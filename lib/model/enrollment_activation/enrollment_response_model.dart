class EnrollmentResponse {
  final String uuid;
  final String activationCode;
  final String message;
  final DateTime expiresAt;

  EnrollmentResponse({
    required this.uuid,
    required this.activationCode,
    required this.message,
    required this.expiresAt,
  });

  factory EnrollmentResponse.fromJson(Map<String, dynamic> json) {
    return EnrollmentResponse(
      uuid: json['uuid'],
      activationCode: json['activationCode'],
      message: json['message'],
      expiresAt: DateTime.parse(json['expiresAt']),
    );
  }
}
