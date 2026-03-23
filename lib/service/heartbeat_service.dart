import 'dart:async';
import 'package:dio/dio.dart';
import 'package:pulsign_app/repository/device_repository.dart';
import 'package:pulsign_app/service/event_service.dart';

class HeartbeatService {
  static final HeartbeatService instance = HeartbeatService._internal();
  HeartbeatService._internal();

  Timer? _timer;
  DeviceRepository? _repository;
  void Function()? onUnauthorized;

  void start(DeviceRepository repository) {
    _repository = repository;
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _sendHeartbeat(),
    );
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _sendHeartbeat() async {
    try {
      if (_repository == null) return;
      await _repository?.heartbeat();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        events.event('device.replaced', 'Heartbeat 401: device remplacé, retour à l\'enrollment');
        onUnauthorized?.call();
        return;
      }
      events.error('Erreur heartbeat: $e');
    } catch (e) {
      events.error('Erreur heartbeat: $e');
    }
  }
}
