import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pulsign_app/config/api_config.dart';
import 'package:pulsign_app/model/app_update_model.dart';
import 'package:pulsign_app/model/show_media/manifest/device_manifest_model.dart';
import 'package:pulsign_app/model/enrollment_activation/heartbeat_response_model.dart';
import 'package:pulsign_app/model/show_media/manifest/wall_sync_response_model.dart';
import 'package:pulsign_app/service/event_service.dart';

class DeviceRepository {
  late final Dio dio;
  String? _accessToken;

  static const String _configFileName = 'device_config.json';
  static const String _tokenKey = 'access_token';
  static const String _localeKey = 'locale';
  static const String _countryKey = 'country';
  static const String _deviceUuidKey = 'device_uuid';

  Map<String, dynamic>? _configCache;
  File? _configFile;

  DeviceRepository() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
      ),
    );
  }

  /// Récupère le fichier de config (cached)
  Future<File> get _configFileInstance async {
    if (_configFile != null) return _configFile!;
    final dir = await getApplicationDocumentsDirectory();
    _configFile = File('${dir.path}/$_configFileName');
    return _configFile!;
  }

  /// Lit la config depuis le fichier JSON
  Future<Map<String, dynamic>> _readConfig() async {
    if (_configCache != null) return _configCache!;

    final file = await _configFileInstance;

    if (await file.exists()) {
      try {
        final content = await file.readAsString();
        _configCache = jsonDecode(content) as Map<String, dynamic>;
      } catch (e) {
        events.error('Erreur lecture config: $e');
        _configCache = {};
      }
    } else {
      _configCache = {};
    }
    return _configCache!;
  }

  /// Écrit la config dans le fichier JSON
  Future<void> _writeConfig(Map<String, dynamic> config) async {
    _configCache = config;
    final file = await _configFileInstance;
    await file.writeAsString(jsonEncode(config), flush: true);
  }

  Future<void> setAccessToken(String token) async {
    _accessToken = token;
    final config = await _readConfig();
    config[_tokenKey] = token;
    await _writeConfig(config);
  }

  Future<String?> getSavedAccessToken() async {
    final config = await _readConfig();
    final token = config[_tokenKey] as String?;
    if (token != null) {
      _accessToken = token;
    }
    return token;
  }

  Future<void> setLocale(String locale) async {
    final config = await _readConfig();
    config[_localeKey] = locale;
    await _writeConfig(config);
  }

  Future<String?> getLocale() async {
    final config = await _readConfig();
    return config[_localeKey] as String?;
  }

  Future<void> setCountry(String country) async {
    final config = await _readConfig();
    config[_countryKey] = country;
    await _writeConfig(config);
  }

  Future<String?> getCountry() async {
    final config = await _readConfig();
    return config[_countryKey] as String?;
  }

  Future<void> clearLocaleAndCountry() async {
    final config = await _readConfig();
    config.remove(_localeKey);
    config.remove(_countryKey);
    await _writeConfig(config);
  }

  Future<void> clearAccessToken() async {
    _accessToken = null;
    final config = await _readConfig();
    config.remove(_tokenKey);
    await _writeConfig(config);
  }

  Future<void> setDeviceUuid(String uuid) async {
    final config = await _readConfig();
    config[_deviceUuidKey] = uuid;
    await _writeConfig(config);
  }

  Future<String?> getDeviceUuid() async {
    final config = await _readConfig();
    return config[_deviceUuidKey] as String?;
  }

  Future<void> clearDeviceUuid() async {
    final config = await _readConfig();
    config.remove(_deviceUuidKey);
    await _writeConfig(config);
  }

  Future<Map<String, dynamic>?> checkActivationStatus(
    String activationCode,
  ) async {
    final response = await dio.post(
      '/api/device/activation',
      data: {'activationCode': activationCode},
    );
    return response.data as Map<String, dynamic>?;
  }

  static const String _manifestFileName = 'manifest.json';

  Future<DeviceManifest> getManifest() async {
    if (_accessToken == null) {
      throw Exception('Access token non defini');
    }

    final response = await dio.get(
      '/api/device/manifest',
      options: Options(headers: {'Authorization': 'Bearer $_accessToken'}),
    );

    // Sauvegarder le JSON brut sur disque pour le mode offline
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$_manifestFileName');
      await file.writeAsString(jsonEncode(response.data), flush: true);
    } catch (e) {
      events.error('Erreur sauvegarde manifest: $e');
    }

    final data = response.data;
    if (data == null || data is! Map<String, dynamic>) {
      throw Exception(
        'Réponse manifest invalide (${response.statusCode}): ${data.runtimeType}',
      );
    }
    return DeviceManifest.fromJson(data);
  }

  Future<DeviceManifest?> getSavedManifest() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$_manifestFileName');
    if (!await file.exists()) return null;
    try {
      final content = await file.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;
      return DeviceManifest.fromJson(json);
    } catch (e) {
      events.log(
        'Erreur lecture manifest caché: $e — suppression du cache corrompu',
      );
      try {
        await file.delete();
      } catch (_) {}
    }
    return null;
  }

  Future<HeartbeatResponseModel> heartbeat() async {
    if (_accessToken == null) {
      throw Exception('Access token non defini');
    }

    final response = await dio.get(
      '/api/device/heartbeat',
      options: Options(headers: {'Authorization': 'Bearer $_accessToken'}),
    );
    return HeartbeatResponseModel.fromJson(response.data);
  }

  Future<WallSyncResponseModel> wallSyncReady(int wallId) async {
    if (_accessToken == null) {
      throw Exception('Access token non defini');
    }

    final response = await dio.post(
      '/api/device/wall-sync/ready',
      data: {'wallId': wallId},
      options: Options(headers: {'Authorization': 'Bearer $_accessToken'}),
    );

    return WallSyncResponseModel.fromJson(response.data);
  }

  Future<WallSyncResponseModel> wallSyncStatus(String sessionId) async {
    if (_accessToken == null) {
      throw Exception('Access token non defini');
    }

    final response = await dio.post(
      '/api/device/wall-sync/status',
      data: {'sessionId': sessionId},
      options: Options(headers: {'Authorization': 'Bearer $_accessToken'}),
    );

    return WallSyncResponseModel.fromJson(response.data);
  }

  Future<AppUpdateModel?> checkForUpdate() async {
    if (_accessToken == null) {
      throw Exception('Access token non defini');
    }

    try {
      final response = await dio.get(
        '/api/device/app-update/latest',
        options: Options(headers: {'Authorization': 'Bearer $_accessToken'}),
      );

      return AppUpdateModel.fromJson(response.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null;
      }
      rethrow;
    }
  }
}
