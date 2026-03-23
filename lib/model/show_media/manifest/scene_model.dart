import 'package:pulsign_app/model/show_media/manifest/playlist_model.dart';

class SceneModel {
  final String sceneMode;
  final int position;
  final int duration;
  final Playlist? playlist;

  SceneModel({
    required this.sceneMode,
    required this.position,
    required this.duration,
    this.playlist,
  });

  factory SceneModel.fromJson(Map<String, dynamic> json) {
    return SceneModel(
      sceneMode: json['sceneMode'],
      position: json['position'],
      duration: json['duration'],
      playlist: json['playlist'] != null
          ? Playlist.fromJson(json['playlist'])
          : null,
    );
  }
}
