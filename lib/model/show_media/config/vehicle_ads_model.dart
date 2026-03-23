import 'package:flutter/material.dart';
import 'package:pulsign_app/theme/theme.dart';

class VehicleAdsModel {
  final String? fontFamily;
  final String title;
  final String layout;
  final Color? bgColor;
  final Color? titleColor;
  final Color? priceColor;
  final String brand;
  final String model;
  final String year;
  final String price;
  final String mileage;
  final String fuel;
  final String transmission;
  final String? description;
  final String? imageUrl;

  VehicleAdsModel({
    this.fontFamily,
    required this.title,
    required this.layout,
    this.bgColor,
    this.titleColor,
    this.priceColor,
    required this.brand,
    required this.model,
    required this.year,
    required this.price,
    required this.mileage,
    required this.fuel,
    required this.transmission,
    this.description,
    this.imageUrl,
  });

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  factory VehicleAdsModel.fromJson(Map<String, dynamic>? json) {
    return VehicleAdsModel(
      fontFamily: json?['vehicle_font_family'] as String?,
      title: json?['vehicle_title'] as String? ?? '',
      layout: json?['vehicle_layout'] as String? ?? 'image_left',
      bgColor: AppTheme.hexToColor(
        json?['vehicle_bg_color'] as String? ?? '#1f2937',
      ),
      titleColor: AppTheme.hexToColor(
        json?['vehicle_title_color'] as String? ?? '#ffffff',
      ),
      priceColor: AppTheme.hexToColor(
        json?['vehicle_price_color'] as String? ?? '#c73317',
      ),
      brand: json?['vehicle_brand'] as String? ?? '',
      model: json?['vehicle_model'] as String? ?? '',
      year: json?['vehicle_year'] as String? ?? '',
      price: json?['vehicle_price'] as String? ?? '',
      mileage: json?['vehicle_mileage'] as String? ?? '',
      fuel: json?['vehicle_fuel'] as String? ?? '',
      transmission: json?['vehicle_transmission'] as String? ?? '',
      description: json?['vehicle_description'] as String?,
      imageUrl: json?['vehicle_image_url'] as String?,
    );
  }
}
