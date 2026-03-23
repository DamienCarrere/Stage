import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:pulsign_app/model/enrollment_activation/device_activation_model.dart';
import 'package:pulsign_app/model/show_media/manifest/device_manifest_model.dart';
import 'package:pulsign_app/model/app_update_model.dart';
import 'package:pulsign_app/repository/device_repository.dart';
import 'package:pulsign_app/service/ably_service.dart';
import 'package:pulsign_app/service/app_update_service.dart';
import 'package:pulsign_app/service/event_service.dart';
import 'package:pulsign_app/service/heartbeat_service.dart';
import 'package:pulsign_app/service/media_sync_service.dart';
import 'package:restart_app/restart_app.dart';

enum DeviceState { initial, loading, ready, error, unauthorized }

class DeviceViewModel extends ChangeNotifier {
  final DeviceRepository repository;
  final MediaSyncService mediaSyncService = MediaSyncService();

  DeviceViewModel(this.repository) {
    AppUpdateService.instance.onStatusChanged = (msg) {
      appUpdateMessage = msg;
      notifyListeners();
    };
    AppUpdateService.instance.onConfirmInstall = _requestInstallConsent;
  }

  DeviceState state = DeviceState.initial;
  String? accessToken;
  String? locale;
  String? country;
  String? deviceUuid;
  DeviceManifest? manifest;
  String? errorMessage;
  bool isInitialLoad = true;

  int syncCurrent = 0;
  int syncTotal = 0;
  String syncCurrentFile = '';
  double syncFileProgress = 0.0;

  String? appUpdateMessage;
  AppUpdateModel? pendingAppUpdate;
  Completer<bool>? _installConsentCompleter;

  int _fetchRetryCount = 0;
  static const int _maxFetchRetries = 12;
  static const Duration _fetchRetryDelay = Duration(seconds: 5);

  Future<bool> _requestInstallConsent(AppUpdateModel update) {
    final existing = _installConsentCompleter;
    if (existing != null && !existing.isCompleted) {
      return existing.future;
    }

    pendingAppUpdate = update;
    _installConsentCompleter = Completer<bool>();
    notifyListeners();
    return _installConsentCompleter!.future;
  }

  void resolveInstallConsent(bool accepted) {
    final completer = _installConsentCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(accepted);
    }
    pendingAppUpdate = null;
    if (!accepted) {
      appUpdateMessage = null;
    }
    notifyListeners();
  }

  Future<void> onDeviceActivated(Map<String, dynamic> data) async {
    final activation = DeviceActivation.fromJson(data);

    accessToken = activation.accessToken;
    locale = activation.locale;
    country = activation.country;
    deviceUuid = activation.uuid;

    await repository.setAccessToken(accessToken!);
    await repository.setLocale(locale!);
    await repository.setCountry(country!);
    await repository.setDeviceUuid(deviceUuid!);

    events.event('device.activated', 'Device activé, deviceUuid: $deviceUuid');

    EventService.instance.init(accessToken!);
    AblyService.instance.addOnReconnected(EventService.instance.onReconnected);

    _subscribeToDeviceChannel();
    _startHeartbeat();
    AppUpdateService.instance.start(repository);
    await fetchManifest();
  }

  void _subscribeToDeviceChannel() {
    if (deviceUuid == null) return;

    AblyService.instance.subscribeToDeviceChannel(
      deviceUuid!,
      onManifestUpdated: (_) {
        events.event('manifest.updated', 'Ably: manifest.updated reçu');
        fetchManifest();
      },
      onChannelChanged: (message) {
        final data = Map<String, dynamic>.from(message.data as Map);
        _onDeviceChannelChanged(data);
      },
    );
  }

  Future<void> _onDeviceChannelChanged(Map<String, dynamic> data) async {
    events.event('device.channel_changed', 'Device remplacé, retour à l\'enrollment');
    await reset();
    await Restart.restartApp();
  }

  Future<bool> checkSavedToken() async {
    try {
      final token = await repository.getSavedAccessToken();
      final device = await repository.getDeviceUuid();
      final savedLocale = await repository.getLocale();
      final savedCountry = await repository.getCountry();

      if (token != null) {
        accessToken = token;
        deviceUuid = device;
        locale = savedLocale;
        country = savedCountry;
        events.event('device.restored', 'Token trouvé, deviceUuid: $deviceUuid');

        EventService.instance.init(token);
        AblyService.instance.addOnReconnected(
          EventService.instance.onReconnected,
        );

        _subscribeToDeviceChannel();
        _startHeartbeat();
        AppUpdateService.instance.start(repository);
        await fetchManifest();

        if (state == DeviceState.unauthorized) {
          events.event('error', 'Token invalide (401), nettoyage');
          await repository.clearAccessToken();
          await repository.clearLocaleAndCountry();
          await repository.clearDeviceUuid();
          accessToken = null;
          locale = null;
          country = null;
          deviceUuid = null;
          state = DeviceState.initial;
          return false;
        }

        if (state == DeviceState.error) {
          events.error('Erreur réseau, token conservé pour retry');
          return true;
        }

        return true;
      }
      return false;
    } catch (e) {
      events.error('Erreur vérification token: $e');
      return false;
    }
  }

  Future<void> fetchManifest() async {
    if (isInitialLoad) {
      state = DeviceState.loading;
      notifyListeners();
    }

    try {
      manifest = await repository.getManifest();
      _fetchRetryCount = 0;
      events.event(
        'manifest.loaded',
        'Manifest v${manifest!.version}, orientation=${manifest!.orientation}',
      );

      // Playlist en pause : on garde le cache intact pour ne pas tout re-télécharger au prochain play.
      if (manifest!.isNone) {
        events.event('manifest.loaded', 'Manifest mode=none, sync ignoré (cache préservé)');
        state = DeviceState.ready;
        isInitialLoad = false;
        notifyListeners();
        return;
      }

      syncCurrent = 0;
      syncTotal = 0;
      syncCurrentFile = '';
      syncFileProgress = 0.0;
      await mediaSyncService.sync(
        manifest!,
        onProgress: (current, total) {
          syncCurrent = current;
          syncTotal = total;
          notifyListeners();
        },
        onFileProgress: (filename, progress) {
          syncCurrentFile = filename;
          syncFileProgress = progress;
          notifyListeners();
        },
      );
      syncCurrent = 0;
      syncTotal = 0;
      syncCurrentFile = '';
      syncFileProgress = 0.0;
      state = DeviceState.ready;
      isInitialLoad = false;
      notifyListeners();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        state = DeviceState.unauthorized;
        errorMessage = 'Token invalide ou expiré';
        events.event('error', 'Erreur 401: Token invalide');
        notifyListeners();
        return;
      }
      events.error('Erreur manifest (réseau): $e');
      await _retryOrFallback();
    } catch (e) {
      events.error('Erreur manifest: $e');
      await _retryOrFallback();
    }
  }

  Future<void> _retryOrFallback() async {
    if (isInitialLoad && _fetchRetryCount < _maxFetchRetries) {
      _fetchRetryCount++;
      events.log(
        'Réseau pas prêt, retry $_fetchRetryCount/$_maxFetchRetries dans ${_fetchRetryDelay.inSeconds}s...',
      );
      await Future.delayed(_fetchRetryDelay);
      await fetchManifest();
      return;
    }
    _fetchRetryCount = 0;
    await _fallbackToSavedManifest();
  }

  Future<void> _fallbackToSavedManifest() async {
    final saved = await repository.getSavedManifest();
    if (saved != null) {
      manifest = saved;
      events.event('manifest.loaded', 'Mode offline, manifest caché v${saved.version}');
      syncCurrent = 0;
      syncTotal = 0;
      syncCurrentFile = '';
      syncFileProgress = 0.0;
      await mediaSyncService.sync(
        manifest!,
        onProgress: (current, total) {
          syncCurrent = current;
          syncTotal = total;
          notifyListeners();
        },
        onFileProgress: (filename, progress) {
          syncCurrentFile = filename;
          syncFileProgress = progress;
          notifyListeners();
        },
      );
      syncCurrent = 0;
      syncTotal = 0;
      syncCurrentFile = '';
      syncFileProgress = 0.0;
      state = DeviceState.ready;
      isInitialLoad = false;
    } else {
      state = DeviceState.error;
      errorMessage = 'Pas de connexion et aucun manifest en cache';
      events.event('error', errorMessage!);
    }
    notifyListeners();
  }

  Future<void> reset() async {
    HeartbeatService.instance.stop();
    await repository.clearDeviceUuid();
    await repository.clearAccessToken();
    await repository.clearLocaleAndCountry();
    await AblyService.instance.unsubscribeAll();
    state = DeviceState.initial;
    accessToken = null;
    locale = null;
    country = null;
    manifest = null;
    errorMessage = null;
    isInitialLoad = true;
    notifyListeners();
  }

  void _startHeartbeat() {
    HeartbeatService.instance.onUnauthorized = () async {
      await reset();
      await Restart.restartApp();
    };
    HeartbeatService.instance.start(repository);
  }
}
