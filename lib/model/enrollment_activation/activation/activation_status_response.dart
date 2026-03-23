class ActivationStatusResponse {
  final String status;
  final String message;

  ActivationStatusResponse({
    required this.status,
    required this.message,
  });

  factory ActivationStatusResponse.fromJson(Map<String, dynamic> json) {
    return ActivationStatusResponse(
      status: json['status'],
      message: json['message'],
    );
  }

  bool get isPending => status == 'pending';
  bool get isActivated => status == 'activated';
}
