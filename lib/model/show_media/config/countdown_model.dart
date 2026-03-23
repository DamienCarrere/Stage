import 'package:pulsign_app/service/event_service.dart';

class CountdownModel {
  final String title;
  final DateTime date;
  final String? fontFamily;

  CountdownModel({required this.title, required this.date, this.fontFamily});

  factory CountdownModel.fromJson(Map<String, dynamic>? json) {
    final str = json?['countdown_date'] as String? ?? '';
    DateTime dateParsed = DateTime.now();

    if (str.isNotEmpty) {
      try {
        final parts = str.split(' ');
        if (parts.length >= 2) {
          final datePart = parts[0].split('/');
          final timePart = parts[1].split(':');

          if (datePart.length >= 3 && timePart.length >= 2) {
            dateParsed = DateTime(
              int.parse(datePart[2]),
              int.parse(datePart[1]),
              int.parse(datePart[0]),
              int.parse(timePart[0]),
              int.parse(timePart[1]),
            );
          }
        }
      } catch (e) {
        events.error('Erreur parsing date countdown "$str": $e');
      }
    }

    return CountdownModel(
      title: json?['countdown_title'] as String? ?? '',
      date: dateParsed,
      fontFamily: json?['countdown_font_family'] as String?,
    );
  }
}
