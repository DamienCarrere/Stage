import 'package:pulsign_app/model/show_media/config/weather/weather_forecast_model.dart';

class WeatherModel {
  final String city;
  final int weatherDays;
  final String? fontFamily;

  final int temperature;
  final String condition;
  final String iconUrl;
  final int humidity;
  final int wind;

  final List<WeatherForecastModel> forecast;

  WeatherModel({
    required this.city,
    required this.weatherDays,
    this.fontFamily,
    required this.temperature,
    required this.condition,
    required this.iconUrl,
    required this.humidity,
    required this.wind,
    required this.forecast,
  });

  factory WeatherModel.fromJson(Map<String, dynamic>? json) {
    final weather = json?['_weather'] as Map<String, dynamic>? ?? {};
    final forecastList = weather['forecast'] as List<dynamic>? ?? [];

    return WeatherModel(
      city: weather['city'] as String? ?? '',
      weatherDays: json?['weather_days'] as int? ?? 5,
      fontFamily: json?['weather_font_family'] as String?,
      temperature: (weather['temperature'] as num?)?.toInt() ?? 0,
      condition: weather['condition'] as String? ?? '',
      iconUrl: weather['icon_url'] as String? ?? '',
      humidity: (weather['humidity'] as num?)?.toInt() ?? 0,
      wind: (weather['wind'] as num?)?.toInt() ?? 0,
      forecast: forecastList
          .map((e) => WeatherForecastModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
