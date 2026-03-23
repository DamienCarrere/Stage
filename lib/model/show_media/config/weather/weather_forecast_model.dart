class WeatherForecastModel {
  final String dayName;
  final int temperatureMax;
  final int temperatureMin;
  final String condition;
  final String iconUrl;

  WeatherForecastModel({
    required this.dayName,
    required this.temperatureMax,
    required this.temperatureMin,
    required this.condition,
    required this.iconUrl,
  });

  factory WeatherForecastModel.fromJson(Map<String, dynamic> json) {
    return WeatherForecastModel(
      dayName: json['day_name'] as String? ?? '',
      temperatureMax: (json['temperature_max'] as num?)?.toInt() ?? 0,
      temperatureMin: (json['temperature_min'] as num?)?.toInt() ?? 0,
      condition: json['condition'] as String? ?? '',
      iconUrl: json['icon_url'] as String? ?? '',
    );
  }
}
