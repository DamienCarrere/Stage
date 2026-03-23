import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Configuration centralisée de l'API
class ApiConfig {
  /// URL de base de l'API (depuis .env)
  static String get baseUrl {
    final env = dotenv.env['ENV'] ?? 'PROD';
    final url = dotenv.env['${env.toUpperCase()}_BASE_URL'];
    if (url == null || url.isEmpty) {
      throw Exception('${env.toUpperCase()}_BASE_URL non définie dans .env');
    }
    return url;
  }

  /// Timeout de connexion
  static const Duration connectTimeout = Duration(seconds: 5);

  /// Timeout de réception
  static const Duration receiveTimeout = Duration(seconds: 3);
}
