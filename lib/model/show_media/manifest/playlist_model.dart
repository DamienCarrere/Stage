import 'package:pulsign_app/model/show_media/manifest/playlist_item_model.dart';

class Playlist {
  final int id;
  final String uuid;
  final String name;
  final String? description;
  final bool isActive;
  final List<PlaylistItem> items;

  Playlist({
    required this.id,
    required this.uuid,
    required this.name,
    this.description,
    required this.isActive,
    required this.items,
  });

  factory Playlist.fromJson(Map<String, dynamic> json) {
    return Playlist(
      id: json['id'],
      uuid: json['uuid'],
      name: json['name'],
      description: json['description'],
      isActive: json['isActive'],
      items: (json['items'] as List)
          .map((e) => PlaylistItem.fromJson(e))
          .toList(),
    );
  }
}
