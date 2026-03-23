import 'package:flutter/material.dart';

/// Widget de badge réutilisable pour les modules (vehicle_ads, real_estate, etc.)
class BadgeWidget extends StatelessWidget {
  final String text;
  final Color? backgroundColor;
  final Color? textColor;
  final TextStyle baseStyle;
  final double fontSize;
  final FontWeight fontWeight;

  const BadgeWidget({
    super.key,
    required this.text,
    this.backgroundColor,
    this.textColor,
    required this.baseStyle,
    this.fontSize = 20,
    this.fontWeight = FontWeight.w500,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: baseStyle.copyWith(
          color: textColor,
          fontSize: fontSize,
          fontWeight: fontWeight,
        ),
      ),
    );
  }
}

/// Badge spécifique pour le DPE
class DPEBadgeWidget extends StatelessWidget {
  final String energyClass;
  final Color? textColor;
  final TextStyle baseStyle;

  const DPEBadgeWidget({
    super.key,
    required this.energyClass,
    this.textColor,
    required this.baseStyle,
  });

  Color get _energyColor => switch (energyClass.toUpperCase()) {
    'A' => const Color(0xFF319834),
    'B' => const Color(0xFF33CC31),
    'C' => const Color(0xFFCCFF33),
    'D' => const Color(0xFFFFFF00),
    'E' => const Color(0xFFFFCC00),
    'F' => const Color(0xFFFF9A00),
    'G' => const Color(0xFFFF0000),
    _ => Colors.grey,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _energyColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'DPE : $energyClass',
        style: baseStyle.copyWith(
          color: textColor,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
