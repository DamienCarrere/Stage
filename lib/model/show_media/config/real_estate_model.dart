import 'package:flutter/material.dart';
import 'package:pulsign_app/theme/theme.dart';

class RealEstateModel {
  final String? fontFamily;
  final String title;
  final String layout;
  final Color? bgColor;
  final Color? titleColor;
  final Color? priceColor;
  final String propertyType;
  final String price;
  final String surface;
  final String rooms;
  final String bedrooms;
  final String location;
  final String energyClass;
  final String? description;
  final String? imageUrl;

  RealEstateModel({
    this.fontFamily,
    required this.title,
    required this.layout,
    this.bgColor,
    this.titleColor,
    this.priceColor,
    required this.propertyType,
    required this.price,
    required this.surface,
    required this.rooms,
    required this.bedrooms,
    required this.location,
    required this.energyClass,
    this.description,
    this.imageUrl,
  });

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  String get propertyTypeLabel => switch (propertyType) {
    'apartment' => 'Appartement',
    'house' => 'Maison',
    'land' => 'Terrain',
    'commercial' => 'Local commercial',
    'parking' => 'Parking / Box',
    'other' => 'Autre',
    _ => propertyType,
  };

  factory RealEstateModel.fromJson(Map<String, dynamic>? json) {
    return RealEstateModel(
      fontFamily: json?['realestate_font_family'] as String?,
      title: json?['realestate_title'] as String? ?? '',
      layout: json?['realestate_layout'] as String? ?? 'image_left',
      bgColor: AppTheme.hexToColor(
        json?['realestate_bg_color'] as String? ?? '#1f2937',
      ),
      titleColor: AppTheme.hexToColor(
        json?['realestate_title_color'] as String? ?? '#ffffff',
      ),
      priceColor: AppTheme.hexToColor(
        json?['realestate_price_color'] as String? ?? '#c73317',
      ),
      propertyType: json?['realestate_property_type'] as String? ?? '',
      price: json?['realestate_price'] as String? ?? '',
      surface: json?['realestate_surface'] as String? ?? '',
      rooms: json?['realestate_rooms'] as String? ?? '',
      bedrooms: json?['realestate_bedrooms'] as String? ?? '',
      location: json?['realestate_location'] as String? ?? '',
      energyClass: json?['realestate_energy_class'] as String? ?? '',
      description: json?['realestate_description'] as String?,
      imageUrl: json?['realestate_image_url'] as String?,
    );
  }
}
