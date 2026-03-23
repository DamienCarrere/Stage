import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pulsign_app/config/api_config.dart';

final events = EventService.instance;

class EventService {
  static final EventService instance = EventService._internal();
  EventService._internal();

  File? _logFile;
  String? _accessToken;
  Dio? _dio;
  Timer? _flushTimer;
  bool _flushing = false;

  final Queue<Map<String, dynamic>> _queue = Queue();
  static const int _maxQueueSize = 500;
  static const Duration _flushInterval = Duration(seconds: 30);
  static const int _maxLogFileBytes = 1024 * 1024;

  /// Init file logging (avant que le token soit disponible)
  Future<void> initFile() async {
    try {
      final dir = await getExternalStorageDirectory();
      if (dir == null) return;

      final file = File('${dir.path}/debug.log');

      _truncateLogIfTooLarge(file);

      file.writeAsStringSync(
        '=== Pulsign started ${DateTime.now()} ===\n',
        mode: FileMode.append,
        flush: true,
      );
      _logFile = file;
    } catch (_) {}
  }

  void _truncateLogIfTooLarge(File file) {
    try {
      if (file.existsSync() && file.lengthSync() > _maxLogFileBytes) {
        file.writeAsStringSync(
          '=== log truncated ${DateTime.now()} ===\n',
          mode: FileMode.write,
          flush: true,
        );
      }
    } catch (_) {}
  }

  /// Active l'envoi API + demarre le timer flush
  void init(String accessToken) {
    _accessToken = accessToken;
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
      ),
    );
    _startFlushTimer();
  }

  void _startFlushTimer() {
    _flushTimer?.cancel();
    _flushTimer = Timer.periodic(_flushInterval, (_) => _flush());
  }

  /// A appeler sur reconnexion Ably — flush la queue
  void onReconnected() {
    _flush();
  }

  /// Log de debug — ecrit en local uniquement (pas envoyé au backend)
  void log(dynamic msg) {
    _writeToFile(msg.toString());
  }

  /// Erreur — ecrit en local + enqueue pour le backend
  void error(dynamic msg) {
    final message = msg.toString();
    _writeToFile('[error] $message');
    _enqueue({
      'type': 'error',
      'message': message,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Event semantique explicite
  void event(String type, String message, {int? itemId}) {
    final entry = <String, dynamic>{
      'type': type,
      'message': message,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    };
    if (itemId != null) entry['itemId'] = itemId;

    _writeToFile('[$type] $message');
    _enqueue(entry);
  }

  void _writeToFile(String line) {
    // ignore: avoid_print
    print(line);

    if (_logFile == null) return;
    try {
      _truncateLogIfTooLarge(_logFile!);
      final timestamp = DateTime.now().toIso8601String();
      _logFile!.writeAsStringSync(
        '$timestamp $line\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {}
  }

  void _enqueue(Map<String, dynamic> entry) {
    _queue.addLast(entry);
    while (_queue.length > _maxQueueSize) {
      _queue.removeFirst();
    }
    _flushNow();
  }

  void _flushNow() {
    if (_flushing) return;
    _flush();
  }

  Future<void> _flush() async {
    if (_dio == null || _accessToken == null || _queue.isEmpty) return;
    _flushing = true;

    while (_queue.isNotEmpty) {
      final entry = _queue.first;
      try {
        await _dio!.post(
          '/api/device/events',
          data: entry,
          options: Options(headers: {'Authorization': 'Bearer $_accessToken'}),
        );
        _queue.removeFirst();
      } catch (_) {
        // Arret du flush en cas d'erreur, retry au prochain cycle
        break;
      }
    }

    _flushing = false;
  }
}
