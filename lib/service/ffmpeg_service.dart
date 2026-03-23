import 'dart:ffi';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pulsign_app/service/event_service.dart';

class FfmpegService {
  static final FfmpegService instance = FfmpegService._internal();
  FfmpegService._internal();

  static const List<String> _ffmpegSystemPaths = [
    '/data/local/tmp/ffmpeg',
    '/system/bin/ffmpeg',
    '/system/xbin/ffmpeg',
    '/usr/bin/ffmpeg',
  ];

  static const List<String> _ffprobeSystemPaths = [
    '/data/local/tmp/ffprobe',
    '/system/bin/ffprobe',
    '/system/xbin/ffprobe',
    '/usr/bin/ffprobe',
  ];

  String? _ffmpegPath;
  String? _ffprobePath;

  String? get ffmpegPath => _ffmpegPath;
  String? get ffprobePath => _ffprobePath;

  void Function(String? message)? onStatusChanged;
  String? _lastStatus;

  Future<void>? _initFuture;

  void _setStatus(String? message) {
    _lastStatus = message;
    onStatusChanged?.call(message);
  }

  void ensureAvailable() {
    _initFuture ??= _init();
  }

  Future<void> waitForAvailable() async {
    if (_lastStatus != null) onStatusChanged?.call(_lastStatus);
    _initFuture ??= _init();
    await _initFuture;
  }

  Future<void> _init() async {
    final ff = await _resolve('ffmpeg', _ffmpegSystemPaths);
    final fp = await _resolve('ffprobe', _ffprobeSystemPaths);

    if (ff != null && fp != null) {
      _ffmpegPath = ff;
      _ffprobePath = fp;
      events.log('ffmpeg: $ff | ffprobe: $fp');
    } else {
      events.log('ffmpeg/ffprobe introuvables : crop vidéo désactivé');
    }
    _setStatus(null);
  }

  Future<String?> _resolve(String name, List<String> systemPaths) async {
    // 1. Chemins système (RPi4, /data/local/tmp/ installé par _tryInstallToSystemTmp)
    for (final p in systemPaths) {
      if (await File(p).exists()) return p;
    }
    // 2. Déjà extrait dans le dossier applicatif
    final localPath = await _localPath(name);
    if (await File(localPath).exists()) {
      await Process.run('chmod', ['+x', localPath]);
      final usable = await _tryInstallToSystemTmp(name, localPath);
      return usable ?? localPath;
    }
    // 3. Extraire depuis les assets du bundle APK
    return _extractFromAssets(name, localPath);
  }

  String get _abiFolder {
    final abi = Abi.current();
    if (abi == Abi.androidArm64 || abi == Abi.linuxArm64) return 'arm64-v8a';
    if (abi == Abi.androidArm || abi == Abi.linuxArm) return 'armeabi-v7a';
    return 'arm64-v8a';
  }

  Future<String?> _extractFromAssets(String name, String destPath) async {
    try {
      _setStatus('Initialisation en cours...');
      final data = await rootBundle.load('assets/tools/$_abiFolder/$name');
      await Directory(File(destPath).parent.path).create(recursive: true);
      final tmpPath = '$destPath.tmp';
      await File(tmpPath).writeAsBytes(data.buffer.asUint8List(), flush: true);
      await Process.run('chmod', ['+x', tmpPath]);
      await File(tmpPath).rename(destPath);
      events.log('$name extrait depuis les assets → $destPath');

      // Sur Android TV, le dossier applicatif peut être noexec.
      // On tente de copier vers /data/local/tmp/ qui est souvent exécutable.
      final usable = await _tryInstallToSystemTmp(name, destPath);
      return usable ?? destPath;
    } catch (e) {
      events.log('Échec extraction $name depuis assets : $e');
      return null;
    }
  }

  /// Copie le binaire vers /data/local/tmp/ et vérifie qu'il est exécutable.
  /// Retourne le chemin si succès, null sinon.
  Future<String?> _tryInstallToSystemTmp(String name, String srcPath) async {
    final dest = '/data/local/tmp/$name';
    try {
      await File(srcPath).copy(dest);
      await Process.run('chmod', ['+x', dest]);
      await Process.run(dest, ['-version']).timeout(const Duration(seconds: 5));
      events.log('$name installé dans $dest (exécutable)');
      return dest;
    } catch (_) {
      return null;
    }
  }

  /// Exécute ffprobe et retourne la sortie stdout, ou null en cas d'erreur.
  Future<String?> runFFprobe(List<String> args) async {
    if (_ffprobePath == null) return null;
    try {
      final result = await Process.run(_ffprobePath!, args)
          .timeout(const Duration(seconds: 30));
      if (result.exitCode == 0) return result.stdout as String;
      events.log('ffprobe erreur (${result.exitCode})');
      return null;
    } catch (e) {
      events.log('ffprobe exception: $e');
      return null;
    }
  }

  /// Exécute ffmpeg et retourne true si succès.
  Future<bool> runFFmpeg(
    List<String> args, {
    Duration timeout = const Duration(minutes: 10),
  }) async {
    if (_ffmpegPath == null) return false;
    try {
      final result = await Process.run(_ffmpegPath!, args).timeout(timeout);
      if (result.exitCode == 0) return true;
      events.log('ffmpeg erreur (${result.exitCode}): ${result.stderr}');
      return false;
    } catch (e) {
      events.log('ffmpeg exception: $e');
      return false;
    }
  }

  Future<String> _localPath(String name) async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/tools/$name';
  }
}
