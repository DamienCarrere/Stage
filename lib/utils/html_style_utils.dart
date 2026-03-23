import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:pulsign_app/utils/font_utils.dart';

/// Utilitaire pour générer les styles HTML de manière centralisée
class HtmlStyleUtils {
  /// Crée un map de styles HTML standard pour le contenu texte
  static Map<String, Style> buildTextStyles({
    required Color? textColor,
    required double fontSize,
    String? fontFamily,
    double lineHeight = 1.4,
    TextAlign textAlign = TextAlign.center,
  }) {
    return {
      "body": Style(
        color: textColor,
        fontSize: FontSize(fontSize),
        lineHeight: LineHeight(lineHeight),
        textAlign: textAlign,
        margin: Margins.zero,
        padding: HtmlPaddings.zero,
        textDecorationColor: textColor,
        fontFamily: FontUtils.getFontFamily(fontFamily),
      ),
      "p": Style(
        margin: Margins.zero,
        padding: HtmlPaddings.zero,
        textDecorationColor: textColor,
      ),
      "strong": Style(textDecorationColor: textColor),
      "em": Style(textDecorationColor: textColor),
      "u": Style(textDecorationColor: textColor),
      "a": Style(textDecorationColor: textColor),
    };
  }

  /// Crée un style HTML simple (sans les éléments inline)
  static Map<String, Style> buildSimpleStyles({
    required Color? textColor,
    required double fontSize,
    String? fontFamily,
    TextAlign textAlign = TextAlign.left,
    double lineHeight = 1.1,
    double paragraphSpacing = 0.5,
  }) {
    return {
      "body": Style(
        color: textColor,
        fontSize: FontSize(fontSize),
        margin: Margins.zero,
        padding: HtmlPaddings.zero,
        fontFamily: FontUtils.getFontFamily(fontFamily),
        textAlign: textAlign,
        lineHeight: LineHeight(lineHeight),
      ),
      "p": Style(
        margin: Margins.only(bottom: fontSize * paragraphSpacing),
        padding: HtmlPaddings.zero,
        textAlign: textAlign,
      ),
      "u": Style(
        textDecoration: TextDecoration.underline,
        textDecorationColor: textColor,
        textDecorationThickness: 2,
      ),
      "strong": Style(textDecorationColor: textColor),
      "em": Style(textDecorationColor: textColor),
    };
  }
}
