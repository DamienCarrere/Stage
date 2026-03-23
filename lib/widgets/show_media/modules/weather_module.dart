import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pulsign_app/model/show_media/config/weather/weather_model.dart';

class WeatherModule extends StatelessWidget {
  final WeatherModel data;

  const WeatherModule({super.key, required this.data});

  TextStyle _getTextStyle({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
  }) {
    if (data.fontFamily != null) {
      return GoogleFonts.getFont(
        data.fontFamily!,
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
      );
    }
    return TextStyle(fontSize: fontSize, fontWeight: fontWeight, color: color);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.blue.shade800,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            children: [
              Expanded(flex: 2, child: _buildCurrentWeather()),
              if (data.weatherDays > 1 && data.forecast.isNotEmpty) ...[
                const SizedBox(height: 30),
                Expanded(flex: 1, child: _buildForecast()),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentWeather() {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Icône
          Image.network(
            data.iconUrl.replaceAll('@2x', '@4x'),
            width: 150,
            height: 150,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) =>
                const Icon(Icons.cloud, size: 120, color: Colors.white),
          ),

          // Ville
          Text(
            data.city,
            style: _getTextStyle(
              fontSize: 50,
              fontWeight: FontWeight.w500,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          // Température
          Text(
            '${data.temperature}°C',
            style: _getTextStyle(
              fontSize: 85,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          // Condition
          Text(
            data.condition,
            style: _getTextStyle(fontSize: 24, color: Colors.white70),
          ),
          const SizedBox(height: 20),
          // Humidité et Vent
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.water_drop_outlined, color: Colors.white70, size: 24),
              const SizedBox(width: 6),
              Text(
                '${data.humidity}%',
                style: _getTextStyle(fontSize: 20, color: Colors.white70),
              ),
              const SizedBox(width: 25),
              Icon(Icons.air, color: Colors.white70, size: 24),
              const SizedBox(width: 6),
              Text(
                '${data.wind} km/h',
                style: _getTextStyle(fontSize: 20, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildForecast() {
    // Le 1er jour de forecast est aujourd'hui
    final forecastDays = data.forecast
        .skip(1)
        .take(data.weatherDays - 1)
        .toList();

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: forecastDays.map((day) {
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Jour
            Text(
              day.dayName,
              style: _getTextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w500,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 8),
            // Icône
            Image.network(
              day.iconUrl,
              width: 80,
              height: 80,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.cloud, size: 50, color: Colors.white),
            ),
            const SizedBox(height: 8),
            // Températures
            Text(
              '${day.temperatureMax}° / ${day.temperatureMin}°',
              style: _getTextStyle(fontSize: 18, color: Colors.white),
            ),
          ],
        );
      }).toList(),
    );
  }
}
