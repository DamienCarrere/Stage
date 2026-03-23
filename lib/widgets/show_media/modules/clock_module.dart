import 'dart:async';
import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:pulsign_app/utils/font_utils.dart';

class ClockModule extends StatefulWidget {
  final String timezone;
  final String? fontFamily;

  const ClockModule({super.key, required this.timezone, this.fontFamily});

  @override
  State<ClockModule> createState() => _ClockModuleState();
}

class _ClockModuleState extends State<ClockModule> {
  late String _currentTime;
  late String _currentDate;
  late dynamic now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _updateTime();
    _timer = Timer.periodic(Duration(seconds: 1), (_) {
      if (mounted) _updateTime();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _updateTime() {
    try {
      if (widget.timezone.toLowerCase() == 'local') {
        now = DateTime.now();
      } else {
        final location = tz.getLocation(widget.timezone);
        now = tz.TZDateTime.now(location);
      }

      setState(() {
        _currentTime = _formatTime(now);
        _currentDate = _formatDate(now);
      });
    } catch (e) {
      setState(() {
        _currentTime = '--:--';
        _currentDate = 'Timezone invalide';
      });
    }
  }

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formatDate(DateTime dateTime) {
    const weekdays = [
      'Lundi',
      'Mardi',
      'Mercredi',
      'Jeudi',
      'Vendredi',
      'Samedi',
      'Dimanche',
    ];
    const months = [
      'janvier',
      'février',
      'mars',
      'avril',
      'mai',
      'juin',
      'juillet',
      'août',
      'septembre',
      'octobre',
      'novembre',
      'décembre',
    ];

    final weekday = weekdays[dateTime.weekday - 1];
    final day = dateTime.day;
    final month = months[dateTime.month - 1];
    final year = dateTime.year;

    return '$weekday $day $month $year';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      width: double.infinity,
      height: double.infinity,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _currentTime,
              style: FontUtils.getTextStyle(
                widget.fontFamily,
                color: Colors.white,
                fontSize: 180,
                fontWeight: FontWeight.bold,
              ).copyWith(letterSpacing: 8),
            ),

            Text(
              _currentDate,
              style: FontUtils.getTextStyle(
                widget.fontFamily,
                color: Colors.white70,
                fontSize: 58,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
