import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pulsign_app/model/show_media/manifest/device_manifest_model.dart';

class FontPreloadService {
  static final FontPreloadService _instance = FontPreloadService._internal();
  factory FontPreloadService() => _instance;
  FontPreloadService._internal();

  final Set<String> _preloadedFonts = {};

  Future<void> preloadFontsFromManifest(DeviceManifest manifest) async {
    final fontNames = _extractFontNames(manifest);
    final fontsToLoad = fontNames.where((f) => !_preloadedFonts.contains(f));

    // Charger toutes les fonts en parallèle
    await Future.wait(
      fontsToLoad.map((fontName) async {
        await _preloadFont(fontName);
        _preloadedFonts.add(fontName);
      }),
    );
  }

  Set<String> _extractFontNames(DeviceManifest manifest) {
    final fonts = <String>{};
    final items = manifest.allPlaylistItems;
    if (items.isEmpty) return fonts;

    for (final item in items) {
      switch (item.type) {
        case 'menu':
          final fontFamily = item.config?['menu_font_family'] as String?;
          if (fontFamily != null && fontFamily.isNotEmpty) {
            fonts.add(fontFamily);
          }
        case 'text':
          final fontFamily = item.config?['text_font_family'] as String?;
          if (fontFamily != null && fontFamily.isNotEmpty) {
            fonts.add(fontFamily);
          }
        case 'text_image':
          final fontFamily = item.config?['font_family'] as String?;
          if (fontFamily != null && fontFamily.isNotEmpty) {
            fonts.add(fontFamily);
          }
        case 'qr_code':
          final fontFamily = item.config?['qr_font_family'] as String?;
          if (fontFamily != null && fontFamily.isNotEmpty) {
            fonts.add(fontFamily);
          }

        case 'clock':
          final fontFamily = item.config?['clock_font_family'] as String?;
          if (fontFamily != null && fontFamily.isNotEmpty) {
            fonts.add(fontFamily);
          }
        case 'weather':
          final fontFamily = item.config?['weather_font_family'] as String?;
          if (fontFamily != null && fontFamily.isNotEmpty) {
            fonts.add(fontFamily);
          }
        case 'vehicle_ads':
          final fontFamily = item.config?['vehicle_font_family'] as String?;
          if (fontFamily != null && fontFamily.isNotEmpty) {
            fonts.add(fontFamily);
          }
        case 'real_estate':
          final fontFamily = item.config?['realestate_font_family'] as String?;
          if (fontFamily != null && fontFamily.isNotEmpty) {
            fonts.add(fontFamily);
          }
      }
    }
    return fonts;
  }

  Future<void> _preloadFont(String fontName) async {
    try {
      // Précharger tous les fontWeight (sinon ça fait un chargement visible de la font lors du premier passage de la playlist)
      final styles = [
        GoogleFonts.getFont(fontName, fontWeight: FontWeight.normal),
        GoogleFonts.getFont(fontName, fontWeight: FontWeight.w500),
        GoogleFonts.getFont(fontName, fontWeight: FontWeight.bold),
      ];
      await GoogleFonts.pendingFonts(styles);
    } catch (_) {}
  }

  void clear() {
    _preloadedFonts.clear();
  }
}
