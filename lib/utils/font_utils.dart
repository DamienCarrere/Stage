import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Utilitaire pour gérer les fonts Google de manière centralisée
class FontUtils {
  /// Retourne le fontFamily pour une police Google donnée, ou null si non spécifiée
  static String? getFontFamily(String? fontFamily) {
    if (fontFamily == null) return null;
    return GoogleFonts.getFont(fontFamily).fontFamily;
  }

  /// Crée un TextStyle avec la police Google spécifiée et les paramètres additionnels
  static TextStyle getTextStyle(
    String? fontFamily, {
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
  }) {
    if (fontFamily != null) {
      return GoogleFonts.getFont(
        fontFamily,
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
      );
    }
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }
}
