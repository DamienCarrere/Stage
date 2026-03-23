import 'package:flutter/material.dart';

class AppTheme {
  static const Color bgDark = Color(0xFF1E1510);
  static const Color bgCard = Color(0xFF2A1F18);
  static const Color accent = Color(0xFFD4713A);
  static const Color accentLight = Color(0xFFE8A06A);

  /// Convertit une couleur hex en Color
  static Color hexToColor(String hex) {
    try {
      hex = hex.replaceFirst('#', '').toUpperCase();

      if (hex.length != 6) {
        return Colors.black;
      }
      return Color(int.parse('FF$hex', radix: 16));
    } catch (e) {
      return Colors.black;
    }
  }
}
