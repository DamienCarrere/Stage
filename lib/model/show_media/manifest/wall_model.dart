import 'package:pulsign_app/model/show_media/manifest/wall_device_model.dart';

class WallModel {
  final int id;
  final String name;
  final int rows;
  final int columns;
  final List<WallDeviceModel> devices;

  WallModel({
    required this.id,
    required this.name,
    required this.rows,
    required this.columns,
    required this.devices,
  });

  factory WallModel.fromJson(Map<String, dynamic> json) {
    return WallModel(
      id: json['id'] ?? '0',
      name: json['name'] ?? '',
      rows: json['rows'] ?? '1',
      columns: json['columns'] ?? '1',
      devices:
          (json['devices'] as List?)
              ?.map((e) => WallDeviceModel.fromJson(e))
              .toList() ??
          [],
    );
  }

  int get totalScreens => rows * columns;
}
