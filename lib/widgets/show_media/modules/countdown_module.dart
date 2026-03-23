import 'dart:async';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:pulsign_app/model/show_media/config/countdown_model.dart';
import 'package:pulsign_app/utils/font_utils.dart';

class CountdownModule extends StatefulWidget {
  final CountdownModel data;
  final String? fontFamily;

  const CountdownModule({super.key, required this.data, this.fontFamily});

  @override
  State<CountdownModule> createState() => _CountdownModuleState();
}

class _CountdownModuleState extends State<CountdownModule> {
  late Duration remaining;
  late Timer _timer;
  final _autoSizeGroup = AutoSizeGroup();

  @override
  void initState() {
    super.initState();
    _remainingTime();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _remainingTime();
    });
  }

  void _remainingTime() {
    if (!mounted) return;
    setState(() {
      remaining = widget.data.date.difference(DateTime.now());
      if (remaining.isNegative) {
        remaining = Duration.zero;
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final days = remaining.inDays;
    final hours = remaining.inHours % 24;
    final minutes = remaining.inMinutes % 60;
    final seconds = remaining.inSeconds % 60;

    final showDays = days > 0;
    final showHours = showDays || hours > 0;
    final showMinutes = showHours || minutes > 0;

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.fromARGB(255, 97, 4, 150),
            Color.fromARGB(255, 163, 36, 213),
            Color.fromARGB(255, 201, 60, 230),
          ],
        ),
      ),

      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.data.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 40, left: 40, right: 40),
              child: Text(
                widget.data.title,
                style: FontUtils.getTextStyle(
                  widget.data.fontFamily,
                  color: Colors.white,
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showDays) ...[
                  _timeBlock(days.toString().padLeft(2, '0'), 'Jours'),
                  _timeSeparator(),
                ],
                if (showHours) ...[
                  _timeBlock(hours.toString().padLeft(2, '0'), 'Heures'),
                  _timeSeparator(),
                ],
                if (showMinutes) ...[
                  _timeBlock(minutes.toString().padLeft(2, '0'), 'Minutes'),
                  _timeSeparator(),
                ],
                _timeBlock(seconds.toString().padLeft(2, '0'), 'Secondes'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeBlock(String value, String label) {
    return Column(
      children: [
        AutoSizeText(
          value,
          style: FontUtils.getTextStyle(
            widget.data.fontFamily,
            color: Colors.white,
            fontSize: 120,
            fontWeight: FontWeight.bold,
          ).copyWith(fontFeatures: [FontFeature.tabularFigures()]),
          group: _autoSizeGroup,
          maxFontSize: 120,
          minFontSize: 40,
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: FontUtils.getTextStyle(
            widget.data.fontFamily,
            color: Colors.white,
            fontSize: 18,
          ),
        ),
      ],
    );
  }

  Widget _timeSeparator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 30, left: 12, right: 12),
      child: AutoSizeText(
        ':',
        style: FontUtils.getTextStyle(
          widget.data.fontFamily,
          color: Colors.white,
          fontSize: 120,
          fontWeight: FontWeight.bold,
        ),
        group: _autoSizeGroup,
        maxFontSize: 120,
        minFontSize: 40,
      ),
    );
  }
}
