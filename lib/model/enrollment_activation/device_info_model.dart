class DeviceInfo {
  final String model;
  final String os;
  final String screenResolution;

  DeviceInfo({
    required this.model,
    required this.os,
    required this.screenResolution,
  });

  Map<String, dynamic> toJson() {
    return {
      'model': model,
      'os': os,
      'screenResolution': screenResolution,
    };
  }
}
