import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pulsign_app/model/app_update_model.dart';
import 'package:pulsign_app/repository/device_repository.dart';
import 'package:pulsign_app/service/ably_service.dart';
import 'package:pulsign_app/service/event_service.dart';

class AppUpdateService {
  static final AppUpdateService instance = AppUpdateService._internal();
  AppUpdateService._internal();

  static const _channel = MethodChannel('com.pulsign/device_features');

  bool _isUpdating = false;
  final Dio _dio = Dio();

  void Function(String? message)? onStatusChanged;
  Future<bool> Function(AppUpdateModel update)? onConfirmInstall;

  void start(DeviceRepository repository) {
    unawaited(_cleanupStaleApkOnStartup());
    _checkOnStartup(repository);

    AblyService.instance.addOnReconnected(() {
      _checkOnStartup(repository);
    });

    AblyService.instance.subscribeToUpdatesChannel(
      onAppUpdateAvailable: (message) {
        events.log('app.update.available reçu');
        try {
          final data = Map<String, dynamic>.from(message.data as Map);
          final update = AppUpdateModel.fromJson(data);
          _handleUpdate(update);
        } catch (e) {
          events.error('Erreur parsing mise à jour: $e');
        }
      },
    );
  }

  Future<void> _cleanupStaleApkOnStartup() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final apkPath = '${dir.path}/update.apk';
      final apkFile = File(apkPath);
      if (await apkFile.exists()) {
        await apkFile.delete();
        events.log('APK stale supprimée au démarrage');
      }
    } catch (e) {
      events.error('Erreur cleanup APK stale: $e');
    }
  }

  Future<void> _checkOnStartup(DeviceRepository repository) async {
    try {
      final update = await repository.checkForUpdate();
      if (update != null) {
        await _handleUpdate(update);
      }
    } catch (e) {
      events.error('Erreur check mise à jour: $e');
    }
  }

  Future<void> _handleUpdate(AppUpdateModel update) async {
    if (_isUpdating) return;

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;

      if (!_isNewerVersion(update.version, currentVersion)) return;

      events.log(
        'Mise a jour disponible: ${update.version} (actuelle: $currentVersion)',
      );

      final isOwner = await _isDeviceOwner();
      if (!isOwner) {
        final ask = onConfirmInstall;
        if (ask == null) {
          events.log(
            'Aucun callback de confirmation update disponible, installation ignoree',
          );
          return;
        }

        // 1. Téléchargement silencieux en premier
        final apkPath = await _downloadApk(update);
        if (apkPath == null) return;

        // 2. Popup d'installation seulement après téléchargement complet
        final shouldInstall = await ask(update);
        if (!shouldInstall) {
          events.log('Installation refusee par utilisateur');
          onStatusChanged?.call(null);
          try { await File(apkPath).delete(); } catch (_) {}
          _isUpdating = false;
          return;
        }

        // 3. Installation
        await _installApkFile(apkPath, update);
      } else {
        await _downloadAndInstall(update);
      }
    } catch (e) {
      events.error('Erreur traitement mise a jour: $e');
      _isUpdating = false;
    }
  }

  Future<bool> _isDeviceOwner() async {
    try {
      final result = await _channel.invokeMethod<bool>('isDeviceOwner');
      return result ?? false;
    } catch (e) {
      events.error('Erreur check device owner: $e');
      return false;
    }
  }

  bool _isNewerVersion(String newVersion, String currentVersion) {
    if (currentVersion.isEmpty || currentVersion == '0.0.0') return true;

    try {
      final newParts = newVersion.split('.').map(int.parse).toList();
      final currentParts = currentVersion.split('.').map(int.parse).toList();
      for (int i = 0; i < newParts.length && i < currentParts.length; i++) {
        if (newParts[i] > currentParts[i]) return true;
        if (newParts[i] < currentParts[i]) return false;
      }
      return newParts.length > currentParts.length;
    } catch (_) {
      return true;
    }
  }

  /// Télécharge l'APK et retourne le chemin local, ou null en cas d'erreur.
  Future<String?> _downloadApk(AppUpdateModel update) async {
    _isUpdating = true;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final apkPath = '${dir.path}/update.apk';
      final apkFile = File(apkPath);
      if (await apkFile.exists()) await apkFile.delete();

      events.log('Téléchargement APK: ${update.downloadUrl}');
      onStatusChanged?.call('Téléchargement de la mise à jour ${update.version}...');
      await _dio.download(update.downloadUrl, apkPath);
      onStatusChanged?.call(null);
      return apkPath;
    } catch (e) {
      events.error('Erreur téléchargement APK: $e');
      onStatusChanged?.call(null);
      _isUpdating = false;
      return null;
    }
  }

  /// Lance l'installation d'un APK déjà téléchargé.
  Future<void> _installApkFile(String apkPath, AppUpdateModel update) async {
    try {
      onStatusChanged?.call('Installation de la mise à jour ${update.version}...');
      final success = await _installApk(apkPath);
      if (success) {
        events.log('APK lancée, en attente du redémarrage');
        Future.delayed(const Duration(seconds: 3), () => onStatusChanged?.call(null));
      } else {
        events.error('Échec installation APK');
        onStatusChanged?.call(null);
      }
    } catch (e) {
      events.error('Erreur installation APK: $e');
      onStatusChanged?.call(null);
    } finally {
      _isUpdating = false;
    }
  }

  /// Télécharge et installe en une seule passe (mode device owner).
  Future<void> _downloadAndInstall(AppUpdateModel update) async {
    final apkPath = await _downloadApk(update);
    if (apkPath == null) return;
    await _installApkFile(apkPath, update);
  }

  Future<bool> _installApk(String apkPath) async {
    try {
      final result = await _channel.invokeMethod<bool>('installApk', {
        'path': apkPath,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      events.error('Erreur méthode native installApk: ${e.message}');
      return false;
    }
  }
}
