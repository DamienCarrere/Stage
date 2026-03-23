class DeviceActivation {
  final int id;
  final String uuid;
  final String name;
  final String status;
  final String accessToken;
  final String locale;
  final String country;

  DeviceActivation({
    required this.id,
    required this.uuid,
    required this.name,
    required this.status,
    required this.accessToken,
    required this.locale,
    required this.country,
  });

  factory DeviceActivation.fromJson(Map<String, dynamic> json) {
    return DeviceActivation(
      id: json['id'],
      uuid: json['uuid'],
      name: json['name'],
      status: json['status'],
      accessToken: json['accessToken'],
      locale: json['locale'] as String? ?? 'fr',
      country: json['country'] as String? ?? 'FR',
    );
  }
}
