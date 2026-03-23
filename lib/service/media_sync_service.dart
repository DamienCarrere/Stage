import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pulsign_app/model/show_media/config/media_data_model.dart';
import 'package:pulsign_app/model/show_media/manifest/device_manifest_model.dart';
import 'package:pulsign_app/model/show_media/manifest/playlist_item_model.dart';
import 'package:pulsign_app/service/event_service.dart';
import 'package:pulsign_app/service/font_preload_service.dart';
import 'package:pulsign_app/service/media_size_service.dart';

class MediaSyncService {
  // Singleton pattern
  static final MediaSyncService _instance = MediaSyncService._internal();
  factory MediaSyncService() => _instance;
  MediaSyncService._internal();

  final Dio dio = Dio();
  final FontPreloadService _fontPreloadService = FontPreloadService();
  Directory? _rootDir;

  // Dossier 'medias'
  Future<Directory> get rootDir async {
    if (_rootDir != null) return _rootDir!;
    final appDir = await getApplicationDocumentsDirectory();
    _rootDir = Directory('${appDir.path}/medias');

    if (!await _rootDir!.exists()) {
      await _rootDir!.create();
    }
    return _rootDir!;
  }

  // Dossier par mediaType
  Future<Directory> getTypeDir(String type) async {
    final root = await rootDir;
    final typeDir = Directory('${root.path}/$type');

    if (!await typeDir.exists()) {
      await typeDir.create();
    }
    return typeDir;
  }

  // Path pour un fichier
  Future<String> getLocalPath(String type, String filename) async {
    final typeDir = await getTypeDir(type);
    return '${typeDir.path}/$filename';
  }

  // Liste de fichiers pour un mediaType
  Future<Set<String>> getLocalFiles(String type) async {
    final typeDir = await getTypeDir(type);

    if (!await typeDir.exists()) {
      return {};
    }

    final files = await typeDir.list().toList();

    return files.map((file) => file.path.split('/').last).toSet();
  }

  // Récupére tous les dossiers de types qui existent
  Future<Set<String>> getLocalTypes() async {
    final root = await rootDir;

    if (!await root.exists()) {
      return {};
    }

    final typeDirs = await root.list().toList();
    return typeDirs.map((dir) => dir.path.split('/').last).toSet();
  }

  // Extraire le filename depuis l'URL
  String getFileNameFromUrl(String url) {
    return Uri.parse(url).pathSegments.last;
  }

  // Extraire l'URL du media depuis le config (selon le type)
  String? getMediaUrlFromConfig(Map<String, dynamic>? config, String type) {
    if (config == null) return null;

    return switch (type) {
      'qrcode' => config['qr_image_url'] as String?,
      'vehicle_ads' => config['vehicle_image_url'] as String?,
      'real_estate' => config['realestate_image_url'] as String?,
      _ => config['mediaUrl'] as String?,
    };
  }

  // Extraire les URLs des médias d'un type depuis le manifest (via config)
  Map<String, String> getMediaUrlsByType(DeviceManifest manifest, String type) {
    final items = _getEnabledPlaylistItems(manifest);
    if (items.isEmpty) return {};

    final urls = <String, String>{};

    for (final item in items) {
      if (item.type != type) continue;

      if (type == 'menu') {
        // Cas spécial : plusieurs URLs
        for (final url in getMenuUrls(item.config)) {
          urls[getFileNameFromUrl(url)] = url;
        }
      } else {
        // Cas standard : une seule URL
        final url = getMediaUrlFromConfig(item.config, item.type);
        if (url != null) {
          urls[getFileNameFromUrl(url)] = url;
        }
      }
    }

    return urls;
  }

  List<PlaylistItem> _getEnabledPlaylistItems(DeviceManifest manifest) {
    return manifest.allPlaylistItems.where((item) => item.enabled).toList();
  }

  Map<String, Map<String, String>> _getExpectedMediaByType(
    DeviceManifest manifest,
  ) {
    final items = _getEnabledPlaylistItems(manifest);
    if (items.isEmpty) return {};

    final expectedByType = <String, Map<String, String>>{};

    for (final item in items) {
      if (item.type == 'menu') {
        final urls = getMenuUrls(item.config);
        if (urls.isEmpty) continue;
        final entry = expectedByType.putIfAbsent('menu', () => {});
        for (final url in urls) {
          entry[getFileNameFromUrl(url)] = url;
        }
      } else {
        final url = getMediaUrlFromConfig(item.config, item.type);
        if (url == null) continue;
        expectedByType.putIfAbsent(
          item.type,
          () => {},
        )[getFileNameFromUrl(url)] = url;
      }
    }

    return expectedByType;
  }

  // Télécharger un fichier de manière atomique :
  // écrit dans un .tmp, renomme seulement si succès, supprime .tmp si échec.
  Future<void> downloadFile(
    String url,
    String localPath, {
    void Function(int received, int total)? onReceiveProgress,
  }) async {
    final tmpPath = '$localPath.tmp';
    try {
      await dio.download(url, tmpPath, onReceiveProgress: onReceiveProgress);
      await File(tmpPath).rename(localPath);
    } catch (e) {
      try {
        await File(tmpPath).delete();
      } catch (_) {}
      rethrow;
    }
  }

  // Supprimer un typeDir (récursiv)
  Future<void> deleteTypeDir(String type) async {
    final root = await rootDir;
    final typeDir = Directory('${root.path}/$type');

    if (await typeDir.exists()) {
      await typeDir.delete(recursive: true);
    }
  }

  // Sync par type de média
  Future<void> syncMediaType(
    DeviceManifest manifest,
    String type, {
    void Function(String url)? onFileDownloaded,
    void Function(int delta)? onBytesReceived,
    void Function(String filename, double progress)? onFileProgress,
  }) async {
    // Fichiers attendus (depuis config.mediaUrl)
    final expectedFiles = getMediaUrlsByType(manifest, type);

    // Fichiers locaux
    final localFiles = await getLocalFiles(type);

    // A télécharger
    final filesToDownload = expectedFiles.keys.toSet().difference(localFiles);

    // A supprimer (les fichiers crop vidéo sont protégés, ils suivent le cycle de la source)
    Set<String> effectiveExpected = expectedFiles.keys.toSet();
    if (type == 'video') {
      final cropKeep = localFiles.where((f) {
        return expectedFiles.keys.any((e) {
          final stem = e.endsWith('.mp4') ? e.substring(0, e.length - 4) : e;
          return f.startsWith('${stem}_crop') && f.endsWith('.mp4');
        });
      }).toSet();
      effectiveExpected = {...expectedFiles.keys.toSet(), ...cropKeep};
    }
    final filesToDelete = localFiles.difference(effectiveExpected);

    var downloadOk = 0;
    var downloadKo = 0;
    for (final filename in filesToDownload) {
      final url = expectedFiles[filename]!;
      onFileProgress?.call(filename, 0.0);
      try {
        final localPath = await getLocalPath(type, filename);
        var lastReceived = 0;
        await downloadFile(
          url,
          localPath,
          onReceiveProgress: (received, total) {
            final delta = received - lastReceived;
            lastReceived = received;
            if (delta > 0) onBytesReceived?.call(delta);
            if (total > 0) onFileProgress?.call(filename, received / total);
          },
        );
        downloadOk++;
        onFileDownloaded?.call(url);
      } catch (e) {
        downloadKo++;
        onFileDownloaded?.call(url); // compte même les échecs pour ne pas bloquer la progression
        events.error('Erreur download [$type/$filename]: $e');
      }
    }

    var deleteOk = 0;
    var deleteKo = 0;
    for (final filename in filesToDelete) {
      try {
        final localPath = await getLocalPath(type, filename);
        final file = File(localPath);
        if (await file.exists()) {
          await file.delete();
          deleteOk++;
        }
      } catch (e) {
        deleteKo++;
        events.error('Erreur delete [$type/$filename]: $e');
      }
    }

    events.log(
      'Sync media [$type] download(ok:$downloadOk ko:$downloadKo) '
      'delete(ok:$deleteOk ko:$deleteKo)',
    );
  }

  Future<void> purgeOrphanMedia(DeviceManifest manifest) async {
    final expectedByType = _getExpectedMediaByType(manifest);
    final expectedTypes = expectedByType.keys.toSet();
    final localTypes = await getLocalTypes();

    for (final type in localTypes) {
      if (!expectedTypes.contains(type)) {
        try {
          await deleteTypeDir(type);
          events.log('Purge type orphelin: $type');
        } catch (e) {
          events.error('Erreur purge type orphelin [$type]: $e');
        }
        continue;
      }

      final localFiles = await getLocalFiles(type);
      final expectedFiles = expectedByType[type]!.keys.toSet();

      // Pour les vidéos, les fichiers crop (_crop_X_Y.mp4) d'une vidéo attendue
      // ne sont pas des orphelins : ils disparaissent quand la vidéo source disparaît.
      Set<String> effectiveExpected = expectedFiles;
      if (type == 'video') {
        final cropKeep = localFiles.where((f) {
          return expectedFiles.any((e) {
            final stem = e.endsWith('.mp4') ? e.substring(0, e.length - 4) : e;
            return f.startsWith('${stem}_crop') && f.endsWith('.mp4');
          });
        }).toSet();
        effectiveExpected = {...expectedFiles, ...cropKeep};
      }

      final orphans = localFiles.difference(effectiveExpected);
      for (final filename in orphans) {
        try {
          final path = await getLocalPath(type, filename);
          final file = File(path);
          if (await file.exists()) {
            await file.delete();
          }
        } catch (e) {
          events.error('Erreur purge fichier orphelin [$type/$filename]: $e');
        }
      }
    }
  }

  // Sync complet (tout le process)
  Future<void> sync(
    DeviceManifest manifest, {
    void Function(int current, int total)? onProgress,
    void Function(String filename, double progress)? onFileProgress,
  }) async {
    final expectedByType = _getExpectedMediaByType(manifest);
    final expectedTypes = expectedByType.keys.toSet();

    // Pré-calculer les fichiers à télécharger par type
    final toDownloadByType = <String, Map<String, String>>{};
    for (final type in expectedTypes) {
      final expected = expectedByType[type]!;
      final local = await getLocalFiles(type);
      final missing = expected.keys.toSet().difference(local);
      if (missing.isNotEmpty) {
        toDownloadByType[type] = {for (final f in missing) f: expected[f]!};
      }
    }

    // Récupérer les tailles via HEAD requests parallèles
    final allUrls = toDownloadByType.values.expand((m) => m.values).toList();
    final urlSizes = await MediaSizeService.instance.fetchSizes(allUrls);
    final totalBytes = urlSizes.values.fold(0, (s, v) => s + v);

    // Si aucun Content-Length disponible, fallback sur le nombre de fichiers
    final useBytes = totalBytes > 0;
    final total = useBytes ? totalBytes : allUrls.length;

    int current = 0;
    if (total > 0) onProgress?.call(0, total);

    // Pour chaque type appeler syncMediaType en parallèle
    await Future.wait(
      expectedTypes.map(
        (type) => syncMediaType(
          manifest,
          type,
          // Mode bytes : progression chunk par chunk via onReceiveProgress
          onBytesReceived: useBytes && total > 0
              ? (delta) {
                  current += delta;
                  onProgress?.call(current, total);
                }
              : null,
          // Fallback fichiers : progression à la fin de chaque fichier
          onFileDownloaded: !useBytes && total > 0
              ? (url) {
                  current += 1;
                  onProgress?.call(current, total);
                }
              : null,
          onFileProgress: onFileProgress,
        ),
      ),
    );

    // Deuxième passe: purge globale des orphelins (fichiers + types)
    await purgeOrphanMedia(manifest);

    // Précharger les polices Google Fonts
    await _fontPreloadService.preloadFontsFromManifest(manifest);
  }

  // Récupérer les path locaux des médias
  Future<List<MediaData>> getLocalMediaPaths(List<PlaylistItem> items) async {
    final result = <MediaData>[];

    final sortItems = items.where((item) => item.enabled).toList()
      ..sort((a, b) => a.position.compareTo(b.position));

    for (final item in sortItems) {
      if (item.config?['mediaUrl'] == null) continue;

      final url = item.config!['mediaUrl'] as String;
      final filename = getFileNameFromUrl(url);
      final path = await getLocalPath(item.type, filename);

      final file = File(path);
      if (await file.exists()) {
        result.add(MediaData(path: path, duration: item.duration));
      }
    }
    return result;
  }

  // Méthode pour extraire les url d'un menu (MODULE MENU UNIQUEMENT)
  List<String> getMenuUrls(Map<String, dynamic>? config) {
    final urls = <String>[];
    if (config == null) return urls;

    //Background
    final bgUrl = config['menu_bg_media_url'] as String?;
    if (bgUrl != null && bgUrl.isNotEmpty) urls.add(bgUrl);

    // Title image
    final titleUrl = config['menu_title_image_url'] as String?;
    if (titleUrl != null && titleUrl.isNotEmpty) urls.add(titleUrl);

    // Item icons
    final menuData = config['menu_data'] as List<dynamic>?;
    if (menuData != null) {
      for (final item in menuData) {
        final iconUrl =
            (item as Map<String, dynamic>?)?['iconMediaUrl'] as String?;
        if (iconUrl != null && iconUrl.isNotEmpty) urls.add(iconUrl);
      }
    }

    return urls;
  }
}
