import 'package:pulsign_app/model/show_media/manifest/playlist_item_model.dart';
import 'package:pulsign_app/model/show_media/manifest/playlist_model.dart';
import 'package:pulsign_app/model/show_media/manifest/scene_model.dart';
import 'package:pulsign_app/model/show_media/manifest/screen_position_model.dart';
import 'package:pulsign_app/model/show_media/manifest/wall_model.dart';

class DeviceManifest {
  final String mode;
  final String? message;
  final Playlist? playlist;
  final String? version;
  final DateTime? updatedAt;
  final ScreenPositionModel? screenPosition;
  final WallModel? wall;
  final List<SceneModel> scenes;
  final String orientation;

  DeviceManifest({
    required this.mode,
    this.message,
    this.playlist,
    this.version,
    this.updatedAt,
    this.screenPosition,
    this.wall,
    this.scenes = const [],
    this.orientation = 'landscape',
  });

  factory DeviceManifest.fromJson(Map<String, dynamic> json) {
    // Parser les scenes
    final List<SceneModel> scenes;
    if (json['scenes'] != null) {
      scenes = (json['scenes'] as List)
          .map((e) => SceneModel.fromJson(e))
          .toList()
        ..sort((a, b) => a.position.compareTo(b.position));
    } else {
      scenes = [];
    }

    // Parser la playlist directe (mode screen)
    Playlist? playlist = json['playlist'] != null
        ? Playlist.fromJson(json['playlist'])
        : null;

    return DeviceManifest(
      mode: json['mode'],
      message: json['message'],
      playlist: playlist,
      version: json['version'],
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : null,
      screenPosition: json['screenPosition'] != null
          ? ScreenPositionModel.fromJson(json['screenPosition'])
          : null,
      wall: json['wall'] != null ? WallModel.fromJson(json['wall']) : null,
      scenes: scenes,
      orientation: json['orientation'] ?? 'landscape',
    );
  }

  bool get isPortrait => orientation == 'portrait';
  bool get isScreenMode => mode == 'screen';
  bool get isWallMode => mode == 'wall';
  bool get hasPlaylist =>
      (playlist != null && playlist!.items.any((item) => item.enabled)) ||
      scenes.isNotEmpty;
  bool get isNone => mode == 'none';

  /// Tous les items de toutes les scènes (pour sync/fonts).
  /// Si pas de scenes, retourne les items de la playlist directe.
  List<PlaylistItem> get allPlaylistItems {
    if (scenes.isNotEmpty) {
      return scenes
          .expand((scene) => scene.playlist?.items ?? <PlaylistItem>[])
          .toList();
    }
    return playlist?.items ?? [];
  }
}
