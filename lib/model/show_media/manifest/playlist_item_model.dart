class PlaylistItem {
  final int id;
  final String type;
  final int position;
  final int duration;
  final bool enabled;
  final Map<String, dynamic>? config;
  final Map<String, dynamic>? style;

  PlaylistItem({
    required this.id,
    required this.type,
    required this.position,
    required this.duration,
    required this.enabled,
    this.config,
    this.style,
  });

  factory PlaylistItem.fromJson(Map<String, dynamic> json) {
    return PlaylistItem(
      id: json['id'],
      type: json['type'],
      position: json['position'],
      duration: json['duration'],
      enabled: json['enabled'],
      config: json['config'] != null
          ? Map<String, dynamic>.from(json['config'])
          : null,
      style: json['style'] != null
          ? Map<String, dynamic>.from(json['style'])
          : null,
    );
  }
}
