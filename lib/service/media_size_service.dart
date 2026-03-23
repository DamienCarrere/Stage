import 'package:dio/dio.dart';
import 'package:pulsign_app/service/event_service.dart';

/// Récupère la taille des fichiers distants via des HEAD requests parallèles.
/// Utilisé par MediaSyncService pour baser la progression sur les bytes réels.
class MediaSizeService {
  static final MediaSizeService instance = MediaSizeService._();
  MediaSizeService._();

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
    ),
  );

  /// Effectue des HEAD requests en parallèle sur toutes les [urls].
  /// Retourne un Map url → bytes (0 si Content-Length absent ou erreur).
  Future<Map<String, int>> fetchSizes(List<String> urls) async {
    if (urls.isEmpty) return {};

    final results = await Future.wait(urls.map(_fetchSize));
    return Map.fromIterables(urls, results);
  }

  Future<int> _fetchSize(String url) async {
    try {
      final response = await _dio.head(url);
      final raw = response.headers.value('content-length');
      return int.tryParse(raw ?? '') ?? 0;
    } catch (e) {
      events.error('MediaSizeService: HEAD erreur $url : $e');
      return 0;
    }
  }
}
