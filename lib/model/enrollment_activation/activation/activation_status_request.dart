class ActivationStatusRequest {
  final String activationCode;

  ActivationStatusRequest({
    required this.activationCode,
  });

  Map<String, dynamic> toJson() {
    return {
      'activationCode': activationCode,
    };
  }
}
