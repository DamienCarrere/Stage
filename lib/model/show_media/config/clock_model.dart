class ClockModel {
  final String timezone;
  final String? fontFamily;

  ClockModel({required this.timezone, this.fontFamily});

  factory ClockModel.fromJson(Map<String, dynamic>? json) {
    return ClockModel(
      timezone: json?['timezone'] as String? ?? 'Europe/Paris',
      fontFamily: json?['clock_font_family'] as String?,
    );
  }
}
