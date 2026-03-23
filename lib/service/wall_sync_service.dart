import 'dart:async';
import 'package:ably_flutter/ably_flutter.dart' as ably;
import 'package:pulsign_app/model/show_media/manifest/wall_model.dart';
import 'package:pulsign_app/repository/device_repository.dart';
import 'package:pulsign_app/service/ably_service.dart';
import 'package:pulsign_app/service/ntp_service.dart';
import 'package:pulsign_app/service/event_service.dart';

enum WallSyncState { idle, preloading, waitingSync, playing, error }

class WallSyncService {
  static final WallSyncService instance = WallSyncService._internal();
  WallSyncService._internal();

  final DeviceRepository _deviceRepository = DeviceRepository();
  final AblyService _ablyService = AblyService.instance;
  final NtpService _ntpService = NtpService.instance;

  WallSyncState _state = WallSyncState.idle;
  WallSyncState get state => _state;

  WallModel? _wall;
  int _totalDurationMs = 0;

  DateTime? _startAt;

  int serverOffsetMs = 0;
  int readyCount = 0;
  int expectedCount = 0;

  StreamSubscription? _wallStartSubscription;
  Timer? _retryTimer;
  Timer? _errorRecoveryTimer;
  Timer? _syncTimeoutTimer;
  void Function()? _reconnectedCallback;
  int _generation = 0;
  static const Duration _retryDelay = Duration(seconds: 15);
  static const Duration _syncTimeout = Duration(seconds: 90);

  void Function(DateTime startTime)? onPlaybackStart;
  void Function(WallSyncState state)? onStateChanged;

  Future<void> init({
    required WallModel wall,
    required int totalDurationMs,
  }) async {
    // Réinitialiser l'état du cycle précédent
    _startAt = null;
    serverOffsetMs = 0;
    readyCount = 0;
    expectedCount = 0;
    _state = WallSyncState.idle;
    _generation++;

    // Déregistrer l'ancien callback de reconnexion si existant
    if (_reconnectedCallback != null) {
      _ablyService.removeOnReconnected(_reconnectedCallback!);
    }
    _reconnectedCallback = () {
      if (_state == WallSyncState.waitingSync || _state == WallSyncState.error) {
        events.log('WallSync: Ably reconnecté, retry reportReady');
        _cancelRetryTimer();
        reportReady();
      }
    };
    _ablyService.addOnReconnected(_reconnectedCallback!);

    _wall = wall;
    _totalDurationMs = totalDurationMs;

    await _ntpService.sync();

    // Cancel l'ancienne souscription avant d'en créer une nouvelle
    await _wallStartSubscription?.cancel();
    _wallStartSubscription = null;

    // S'abonner au channel Ably du wall et attendre l'attachement
    _wallStartSubscription = await _ablyService.subscribeToWallChannel(
      wall.id,
      onWallStart: _onWallStartReceived,
    );
  }

  Future<void> reportReady() async {
    if (_wall == null) {
      throw Exception('Erreur reportReady()');
    }

    _setState(WallSyncState.waitingSync);

    try {
      await _deviceRepository.getSavedAccessToken();

      final response = await _deviceRepository.wallSyncReady(_wall!.id);

      readyCount = response.readyCount;
      expectedCount = response.expectedCount;

      if (response.serverTime != null) {
        final now = DateTime.now().toUtc();
        serverOffsetMs = now.difference(response.serverTime!).inMilliseconds;
      }

      if (response.isStarting && response.startAt != null) {
        events.log('WallSync: all ready, starting at ${response.startAt}');
        _startAt = response.startAt;
        _startPlayback();
      } else if (response.isPlaying && response.startAt != null) {
        events.log('WallSync: joining at ${response.startAt}');
        _startAt = response.startAt;
        _startPlayback();
      } else if (response.isWaiting) {
        if (response.allDevicesReady) {
          // Tous les devices sont prêts mais le backend n'a pas encore envoyé
          // le signal Ably — démarrer immédiatement pour éviter le blocage.
          events.log('WallSync: allDevicesReady mais status=waiting, démarrage forcé');
          _startAt = response.startAt ?? DateTime.now().toUtc();
          _startPlayback();
        } else {
          events.log(
            'WallSync: waiting for ${response.expectedCount - response.readyCount} more devices',
          );
          _startRetryTimer();
        }
      } else if (response.isTimeout) {
        events.error('WallSync: session timeout');
        _setState(WallSyncState.error);
      } else {
        events.log('WallSync: statut inattendu "${response.status}", retry dans ${_retryDelay.inSeconds}s');
        _startRetryTimer();
      }
    } catch (e) {
      events.log('WallSync: reportReady error: $e');
      _startRetryTimer();
    }
  }

  /// wall.sync.start reçu via Ably
  void _onWallStartReceived(ably.Message message) {
    events.log('WallSync: wall.sync.start reçu (état courant: $_state)');

    // Déjà en lecture (déclenché aussi par la réponse HTTP isStarting) → ignorer le doublon Ably
    if (_state == WallSyncState.playing) {
      events.log('WallSync: wall.sync.start ignoré, déjà en lecture');
      return;
    }

    try {
      final data = message.data as Map<dynamic, dynamic>?;
      if (data != null && data['startAt'] != null) {
        final startAtRaw = data['startAt'] as String;
        final parsed = DateTime.parse(startAtRaw);
        _startAt = parsed.toUtc();
        _startPlayback();
      } else {
        events.log('WallSync: invalid wall.sync.start data: ${message.data}');
      }
    } catch (e) {
      events.error('WallSync: erreur parsing wall.sync.start: $e (data=${message.data})');
    }
  }

  void _startRetryTimer() {
    _cancelRetryTimer();
    _retryTimer = Timer(_retryDelay, () {
      if (_state == WallSyncState.playing || _state == WallSyncState.idle) {
        return;
      }
      reportReady();
    });
  }

  void _cancelRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void _startPlayback() {
    _cancelRetryTimer();
    _errorRecoveryTimer?.cancel();
    _errorRecoveryTimer = null;
    _setState(WallSyncState.playing);

    if (_startAt == null || onPlaybackStart == null) return;

    final DateTime nowUtc;
    if (_ntpService.isSync) {
      nowUtc = _ntpService.nowUtc;
    } else {
      nowUtc = DateTime.now().toUtc().subtract(Duration(milliseconds: serverOffsetMs));
    }
    final delayMs = _startAt!.difference(nowUtc).inMilliseconds;
    if (delayMs > 50) {
      // startAt est dans le futur : attendre pour que tous les écrans démarrent simultanément
      final scheduledStartAt = _startAt!;
      final gen = _generation;
      Future.delayed(Duration(milliseconds: delayMs), () {
        if (_generation == gen && onPlaybackStart != null) {
          onPlaybackStart!(scheduledStartAt);
        }
      });
    } else {
      // startAt est dans le passé ou immédiat (isPlaying / rejoin tardif)
      onPlaybackStart!(_startAt!);
    }
  }

  /// Calcule la position actuelle dans le cycle de la playlist
  int calculateCurrentPositionMs() {
    if (_startAt == null || _totalDurationMs <= 0) return 0;

    // Si NTP OK : utiliser NTP. Sinon : compenser avec l'offset serveur (mesuré à reportReady())
    final DateTime nowUtc;
    if (_ntpService.isSync) {
      nowUtc = _ntpService.nowUtc;
    } else {
      // serverOffsetMs = device_local - server_time → correction = -serverOffsetMs
      nowUtc = DateTime.now().toUtc().subtract(Duration(milliseconds: serverOffsetMs));
    }

    final elapsedMs = nowUtc.difference(_startAt!).inMilliseconds;
    if (elapsedMs < 0) return 0;
    return elapsedMs % _totalDurationMs;
  }

  void _startSyncTimeoutTimer() {
    _syncTimeoutTimer?.cancel();
    _syncTimeoutTimer = Timer(_syncTimeout, () {
      if (_state == WallSyncState.waitingSync || _state == WallSyncState.error) {
        events.log('WallSync: timeout ${_syncTimeout.inSeconds}s, démarrage forcé sans sync');
        _startAt = DateTime.now().toUtc();
        _startPlayback();
      }
    });
  }

  void _setState(WallSyncState newState) {
    if (_state != newState) {
      _state = newState;
      onStateChanged?.call(newState);
      if (newState == WallSyncState.waitingSync) {
        _startSyncTimeoutTimer();
      } else if (newState == WallSyncState.playing || newState == WallSyncState.idle) {
        _syncTimeoutTimer?.cancel();
        _syncTimeoutTimer = null;
      }
      if (newState == WallSyncState.error) {
        _scheduleErrorRecovery();
      }
    }
  }

  void _scheduleErrorRecovery() {
    _errorRecoveryTimer?.cancel();
    _errorRecoveryTimer = Timer(const Duration(seconds: 60), () {
      if (_state == WallSyncState.error && _wall != null) {
        events.log('WallSync: error recovery, retry reportReady');
        reportReady();
      }
    });
  }

  void reset() {
    if (_reconnectedCallback != null) {
      _ablyService.removeOnReconnected(_reconnectedCallback!);
      _reconnectedCallback = null;
    }
    _cancelRetryTimer();
    _errorRecoveryTimer?.cancel();
    _errorRecoveryTimer = null;
    _syncTimeoutTimer?.cancel();
    _syncTimeoutTimer = null;
    _wallStartSubscription?.cancel();
    _wallStartSubscription = null;
    _state = WallSyncState.idle;
    _wall = null;
    _totalDurationMs = 0;
    _startAt = null;
    serverOffsetMs = 0;
    readyCount = 0;
    expectedCount = 0;
    onPlaybackStart = null;
    onStateChanged = null;
  }
}
