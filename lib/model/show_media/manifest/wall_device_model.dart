class WallDeviceModel {
  final int deviceId;
  final String? deviceUuid;
  final String? deviceName;
  final int row;
  final int col;
  final int position;

  WallDeviceModel({
    required this.deviceId,
    this.deviceUuid,
    this.deviceName,
    required this.row,
    required this.col,
    required this.position,
  });

  factory WallDeviceModel.fromJson(Map<String, dynamic> json) {
    return WallDeviceModel(
      deviceId: json['deviceId'] ?? 0,
      deviceUuid: json['deviceUuid'],
      deviceName: json['deviceName'],
      row: json['row'] ?? 0,
      col: json['col'] ?? 0,
      position: json['position'] ?? 0,
    );
  }
}
