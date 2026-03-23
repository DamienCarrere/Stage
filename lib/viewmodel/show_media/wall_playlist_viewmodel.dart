import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pulsign_app/model/show_media/manifest/playlist_item_model.dart';
import 'package:pulsign_app/model/show_media/manifest/screen_position_model.dart';
import 'package:pulsign_app/model/show_media/manifest/wall_model.dart';
import 'package:pulsign_app/service/event_service.dart';
import 'package:pulsign_app/service/video_processing_service.dart';
import 'package:pulsign_app/service/ntp_service.dart';
import 'package:pulsign_app/service/wall_sync_service.dart';
import 'package:pulsign_app/viewmodel/show_media/playlist_viewmodel.dart';

enum WallPlaylistState { preloading, waitingSync, playing, error }

class WallPlaylistViewmodel extends PlaylistViewModel {
  final WallModel wall;
  final ScreenPositionModel screenPosition;
  final WallSyncService _syncService = WallSyncService.instance;
  final NtpService _ntpService = NtpService.instance;

  WallPlaylistState _wallState = WallPlaylistState.preloading;
  WallPlaylistState get wallState => _wallState;

  String? initializationMessage;

  Timer? _ntpResyncTimer;

  final Set<int> _wallCroppedIndexes = {};
  final Set<int> _failedCropIndexes = {};
  final Map<int, String> _itemSceneModes = {};
  final Set<int> _activeHwIndexes = {};
  Timer? _hwPrewarmTimer;
  bool _syncActive = false;

  /// True si la vidéo courante doit s'afficher sans WallViewportWrapper.
  /// - PER_DEVICE : chaque écran a sa propre vidéo → full-screen direct
  /// - FULL_WALL + croppée : pre-croppée à viewport size → full-screen direct
  /// - FULL_WALL + non croppée : utiliser WallViewportWrapper comme fallback
  bool get currentVideoBypassesWrapper {
    if (wall.rows * wall.columns == 1) return false;

    final sceneMode = _itemSceneModes[currentIndex]?.toUpperCase() ?? '';
    // PER_DEVICE : contenu propre à chaque écran → plein écran sans wrapper
    if (sceneMode != 'FULL_WALL') return true;

    // FULL_WALL : vidéo pré-croppée → bypass ; image/autre → wrapper (portion du wall)
    if (currentItem?.type != 'video') return false;
    return _wallCroppedIndexes.contains(currentIndex);
  }

  /// Temps accumulé au début de chaque item (précalculé)
  List<int> _itemStartMs = [];

  Alignment get viewportAlignment =>
      screenPosition.getAlignment(wall.rows, wall.columns);

  int get totalDurationMs {
    int total = 0;
    for (final item in items) {
      total += item.duration * 1000;
    }
    return total;
  }

  WallPlaylistViewmodel(
    super.manifest, {
    required this.wall,
    required this.screenPosition,
  }) {
    _syncService.onStateChanged = _onSyncStateChanged;
    _syncService.onPlaybackStart = _onPlaybackStart;
  }

  @override
  void initPlaylist() {
    // En mode wall les items viennent des scènes, pas de manifest.playlist
    if (manifest.scenes.isNotEmpty) {
      final allItems = <PlaylistItem>[];
      _itemSceneModes.clear();
      final sortedScenes = manifest.scenes
          .where((s) => s.playlist != null)
          .toList()
        ..sort((a, b) => a.position.compareTo(b.position));
      for (final scene in sortedScenes) {
        final sceneItems = scene.playlist!.items
            .where((item) => item.enabled)
            .toList()
          ..sort((a, b) => a.position.compareTo(b.position));
        for (final item in sceneItems) {
          _itemSceneModes[allItems.length] = scene.sceneMode;
          allItems.add(item);
        }
      }
      items = allItems;
    } else {
      super.initPlaylist();
    }
    _buildItemStartTable();
  }

  void _buildItemStartTable() {
    _itemStartMs = List.filled(items.length, 0);
    int acc = 0;
    for (int i = 0; i < items.length; i++) {
      _itemStartMs[i] = acc;
      acc += items[i].duration * 1000;
    }
  }

  @override
  Future<void> preloadAll(BuildContext context) async {
    // Capturer les données context-dépendantes avant tout await.
    // RotatedBox (portrait sur écran physiquement landscape) ne modifie pas MediaQuery :
    // la taille retournée est toujours la taille physique landscape.
    // Dans ce cas, on inverse width/height pour obtenir la taille effective du viewport.
    // Utiliser les pixels PHYSIQUES pour le crop vidéo.
    // MediaQuery.sizeOf retourne des pixels logiques, qui peuvent différer des
    // pixels physiques si le density DPI a été ajusté (iiyama 4K, Android TV).
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final logicalSize = MediaQuery.sizeOf(context);
    final physicalSize = Size(logicalSize.width * dpr, logicalSize.height * dpr);
    final contextSize = (manifest.orientation == 'portrait' && physicalSize.width > physicalSize.height)
        ? Size(physicalSize.height, physicalSize.width)
        : physicalSize;

    resizeTarget = contextSize;
    preloadTotal = items.length;
    for (int i = 0; i < items.length; i++) {
      preloadCurrentIndex = i + 1;
      try {
        preloadStatus =
            'Chargement ${items[i].type} ($preloadCurrentIndex/$preloadTotal)...';
        notifyListeners();
        await preloadItem(context, i, items[i]);
      } catch (e, stack) {
        preloadStatus = 'ERREUR: ${items[i].type} - $e';
        notifyListeners();
        events.error('Preload erreur: ${items[i].type} (index $i): $e\n$stack');
        // Si c'est une vidéo FULL_WALL dont le crop a échoué, marquer pour skip
        final sceneMode = _itemSceneModes[i]?.toUpperCase() ?? '';
        if (items[i].type == 'video' && sceneMode == 'FULL_WALL') {
          _failedCropIndexes.add(i);
          events.log('Item $i marqué comme skip (crop FULL_WALL échoué)');
        }
      }
    }

    // Activer les HW decoders uniquement pour les 2 premiers items vidéo
    // (courant + suivant). Le SoC MediaTek supporte ~2-3 slots simultanés ;
    // les autres seront activés dynamiquement 2s avant chaque transition
    // via _scheduleHwPrewarm (non-bloquant).
    final videoKeys = videoControllers.keys.toList()..sort();
    for (int j = 0; j < videoKeys.length && j < 2; j++) {
      final idx = videoKeys[j];
      await setPlayerHwdec(videoControllers[idx]!.player, 'mediacodec-copy');
      _activeHwIndexes.add(idx);
      await Future.delayed(const Duration(milliseconds: 300));
    }
    events.log('HW decoders initiaux: $_activeHwIndexes (${videoControllers.length} players total)');

    // Si un seul device est enregistré dans le mur (ou aucun),
    // inutile d'attendre la sync — démarrer directement.
    if (wall.devices.length <= 1) {
      events.log('WallSync: un seul device, démarrage direct sans sync');
      _syncActive = false;
      isReady = true;
      _setWallState(WallPlaylistState.playing);
      await playCurrentItem();
      startTimer();
      notifyListeners();
      return;
    }

    _syncActive = true;
    await _syncService.init(wall: wall, totalDurationMs: totalDurationMs);

    _setWallState(WallPlaylistState.waitingSync);
    await _syncService.reportReady();
  }

  void _onSyncStateChanged(WallSyncState syncState) {
    switch (syncState) {
      case WallSyncState.waitingSync:
        _setWallState(WallPlaylistState.waitingSync);
        break;
      case WallSyncState.playing:
        _setWallState(WallPlaylistState.playing);
        break;
      case WallSyncState.error:
        _setWallState(WallPlaylistState.error);
        break;
      default:
        break;
    }
  }

  void _onPlaybackStart(DateTime startTime) {
    events.log('WallSync: playback start, NTP offset=${_ntpService.ntpOffsetMs}ms, startAt=$startTime');
    _seekToNtpPosition();

    isReady = true;
    notifyListeners();

    _ntpResyncTimer?.cancel();
    // Resync toutes les 30s pour limiter le drift NTP inter-devices.
    // On passe un threshold de 150ms : si la position est déjà bonne, pas de seek
    // → pas de flush MediaCodec → pas de spike vsync sur le SoC MediaTek.
    _ntpResyncTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      await _ntpService.sync();
      events.log('NTP resync: offset=${_ntpService.ntpOffsetMs}ms');
      _seekToNtpPosition(thresholdMs: 150);
    });
  }

  void _seekToNtpPosition({int thresholdMs = 150}) {
    if (items.isEmpty) return;

    final positionMs = _syncService.calculateCurrentPositionMs();
    _seekToPosition(positionMs, thresholdMs: thresholdMs);
  }

  Future<void> _seekToPosition(int positionMs, {int thresholdMs = 0}) async {
    if (items.isEmpty) return;

    for (int i = 0; i < items.length; i++) {
      final itemDurationMs = items[i].duration * 1000;
      final itemStart = _itemStartMs[i];

      if (itemStart + itemDurationMs > positionMs) {
        // Item dont le crop a échoué : sauter directement au suivant
        if (_failedCropIndexes.contains(i)) {
          events.log('Skip item $i (crop FULL_WALL échoué)');
          return await _seekToPosition((itemStart + itemDurationMs) % totalDurationMs);
        }

        // Position NTP fraîche — calculée juste avant seek/play, sans aucun
        // await entre les deux pour que le timestamp ne soit pas périmé.
        final freshNtpPos = _syncService.calculateCurrentPositionMs();
        final freshOffset = (freshNtpPos - itemStart).clamp(0, itemDurationMs - 1);

        // Si on est déjà sur le bon item, qu'il JOUE, et dans le seuil → skip le seek.
        // Évite de flush MediaCodec inutilement (trigger vsync toggle sur MediaTek).
        // IMPORTANT: ne pas skip si le player est pausé (ex: premier lancement).
        final bundle = videoControllers[i];
        if (currentIndex == i && bundle != null && thresholdMs > 0 &&
            bundle.player.state.playing) {
          final currentPos = bundle.player.state.position.inMilliseconds;
          if ((currentPos - freshOffset).abs() <= thresholdMs) {
            // Déjà en sync, pas de seek. Mais toujours remettre le timer
            // pour que la transition vers l'item suivant se produise.
            final remainingMs = itemDurationMs - freshOffset;
            if (remainingMs > 0) {
              timer?.cancel();
              timer = Timer(Duration(milliseconds: remainingMs), nextItem);
              _scheduleHwPrewarm(i, remainingMs);
            } else {
              timer?.cancel();
              timer = Timer(Duration.zero, nextItem);
            }
            return;
          }
        }

        final switchingItem = currentIndex != i;

        if (switchingItem) {
          videoControllers[currentIndex]?.player.pause();
          currentIndex = i;

          // Si le HW du nouvel item n'a pas été pré-chauffé (pre-warm raté
          // ou join tardif NTP), l'activer maintenant — c'est un setProperty
          // quasi-instantané, l'init réelle se fait au prochain decode.
          if (bundle != null && !_activeHwIndexes.contains(i)) {
            setPlayerHwdec(bundle.player, 'mediacodec-copy');
            _activeHwIndexes.add(i);
          }
        }

        if (bundle != null) {
          // Pause avant seek UNIQUEMENT pour le même item (boucle playlist) :
          // évite le flash de la dernière frame quand on seek vers 0.
          // Pour les transitions inter-items, le player est déjà pausé
          // → pas de flush MediaCodec = pas de vsync toggle sur MediaTek.
          if (!switchingItem) {
            bundle.player.pause();
          }
          bundle.player.seek(Duration(milliseconds: freshOffset));
          bundle.player.play();
        }

        final remainingMs = itemDurationMs - freshOffset;
        timer?.cancel();
        timer = Timer(Duration(milliseconds: remainingMs), nextItem);

        // Programmer le pré-chauffage HW du prochain item 2s avant la transition.
        _scheduleHwPrewarm(i, remainingMs);

        notifyListeners();
        return;
      }
    }

    currentIndex = 0;
    playCurrentItem();
    startTimer();
  }

  @override
  void nextItem() {
    if (!_syncActive) {
      super.nextItem();
      return;
    }
    _seekToNtpPosition();
    // Resync NTP en arrière-plan si le cache est périmé (> 1 min) + recorrection
    _ntpService.syncIfStale().then((_) => _seekToNtpPosition());
  }

  @override
  Future<File> preprocessVideoFile(File file, int index) async {
    if (wall.rows == 1 && wall.columns == 1) return file;

    // Ne cropper que les scènes FULL_WALL
    final sceneMode = _itemSceneModes[index]?.toUpperCase() ?? '';
    if (sceneMode != 'FULL_WALL') {
      events.log('skip crop (PER_DEVICE) index $index');
      return file;
    }

    // Dimensions cibles (taille de l'écran physique)
    final screenW = resizeTarget?.width.round() ?? 0;
    final screenH = resizeTarget?.height.round() ?? 0;

    final dir = file.parent.path;
    final stem = file.uri.pathSegments.last.replaceAll('.mp4', '');
    // Le nom du cache inclut les dimensions cibles pour invalider si elles changent
    final cacheSuffix = screenW > 0
        ? 'cropv2_${screenPosition.col}_${screenPosition.row}_${screenW}x$screenH'
        : 'cropv2_${screenPosition.col}_${screenPosition.row}';
    final cachedPath = '$dir/${stem}_$cacheSuffix.mp4';
    final cachedFile = File(cachedPath);

    if (await cachedFile.exists()) {
      events.log('Vidéo wall croppée déjà en cache : $cachedPath');
      _wallCroppedIndexes.add(index);
      return cachedFile;
    }

    // Obtenir les dimensions via MediaCodec
    int videoWidth = 0;
    int videoHeight = 0;
    final info = await VideoProcessingService.getVideoInfo(file.path);
    if (info == null) {
      events.log('getVideoInfo: impossible de lire les dimensions, skip crop');
      return file;
    }
    videoWidth = info.width;
    videoHeight = info.height;

    if (videoWidth == 0 || videoHeight == 0) {
      events.log('ffprobe: dimensions inconnues, skip crop');
      return file;
    }

    final portionW = videoWidth ~/ wall.columns;
    final portionH = videoHeight ~/ wall.rows;
    final cropX = screenPosition.col * portionW;
    final cropY = screenPosition.row * portionH;

    // Dimensions de sortie : min(écran physique, portion source).
    // - Si l'écran est plus petit que la portion (ex: vidéo 4K, mur 1080p) → downscale.
    // - Si l'écran est plus grand (ex: 4K avec force1080p, portion déjà 1920x1080) → pas d'upscale inutile.
    final outW = screenW > 0 ? portionW.clamp(1, screenW) : portionW;
    final outH = screenH > 0 ? portionH.clamp(1, screenH) : portionH;

    // Rien à faire si la vidéo correspond déjà exactement à la sortie attendue
    if (portionW == videoWidth && portionH == videoHeight &&
        outW == videoWidth && outH == videoHeight) {
      return file;
    }

    preloadStatus =
        'Crop vidéo wall (col=${screenPosition.col}, row=${screenPosition.row})...';
    notifyListeners();

    events.log(
      'MediaCodec crop: ${videoWidth}x$videoHeight '
      '→ crop ${portionW}x$portionH@($cropX,$cropY) '
      '→ ${outW}x$outH',
    );

    final success = await VideoProcessingService.cropVideo(
      inputPath: file.path,
      outputPath: cachedPath,
      cropX: cropX,
      cropY: cropY,
      cropWidth: portionW,
      cropHeight: portionH,
      outputWidth: outW,
      outputHeight: outH,
    );

    if (success && await cachedFile.exists()) {
      // Valider que le fichier crop n'est pas tronqué :
      // on attend au moins 5% de la taille source (heuristique simple).
      final srcSize = await file.length();
      final outSize = await cachedFile.length();
      final minExpected = (srcSize * 0.05).round();
      if (outSize < minExpected || outSize < 50000) {
        events.error(
          'Crop tronqué détecté (${outSize}B vs source ${srcSize}B) — suppression',
        );
        try { await cachedFile.delete(); } catch (_) {}
        throw Exception('Crop FULL_WALL tronqué (codec incompatible?)');
      }
      events.log('MediaCodec crop OK : $cachedPath (${outSize ~/ 1024}KB)');
      _wallCroppedIndexes.add(index);
      return cachedFile;
    }
    throw Exception('Crop FULL_WALL échoué (MediaCodec error)');
  }

  /// Programme l'activation HW du prochain item 2s avant la transition.
  /// Fire-and-forget : tourne en arrière-plan sans bloquer la lecture.
  void _scheduleHwPrewarm(int currentItemIdx, int remainingMs) {
    _hwPrewarmTimer?.cancel();
    if (remainingMs <= 2500) return; // pas assez de temps, on fera au switch

    final nextIdx = (currentItemIdx + 1) % items.length;
    if (!videoControllers.containsKey(nextIdx)) return;
    if (_activeHwIndexes.contains(nextIdx)) return; // déjà actif

    _hwPrewarmTimer = Timer(
      Duration(milliseconds: remainingMs - 2000),
      () => _doHwRotation(currentItemIdx),
    );
  }

  /// Libère l'ancien HW decoder PUIS active le suivant.
  /// Ordre crucial : le SoC a ~2 slots max, il faut libérer avant d'allouer.
  Future<void> _doHwRotation(int currentItemIdx) async {
    final nextIdx = (currentItemIdx + 1) % items.length;

    // 1. D'abord libérer l'ancien (2 positions en arrière)
    final oldIdx = (currentItemIdx - 1 + items.length) % items.length;
    if (oldIdx != currentItemIdx &&
        oldIdx != nextIdx &&
        _activeHwIndexes.contains(oldIdx)) {
      final oldBundle = videoControllers[oldIdx];
      if (oldBundle != null) {
        oldBundle.player.pause();
        await setPlayerHwdec(oldBundle.player, 'no');
        _activeHwIndexes.remove(oldIdx);
        events.log('HW release: index $oldIdx désactivé');
      }
    }

    // 2. Ensuite activer le suivant (slot libéré)
    final nextBundle = videoControllers[nextIdx];
    if (nextBundle != null && !_activeHwIndexes.contains(nextIdx)) {
      await setPlayerHwdec(nextBundle.player, 'mediacodec-copy');
      _activeHwIndexes.add(nextIdx);
      events.log('HW pre-warm: index $nextIdx activé');
    }
  }

  void _setWallState(WallPlaylistState newState) {
    if (_wallState != newState) {
      _wallState = newState;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _ntpResyncTimer?.cancel();
    _hwPrewarmTimer?.cancel();
    _syncService.reset();
    super.dispose();
  }
}
