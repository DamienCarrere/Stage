import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:pulsign_app/model/show_media/config/clock_model.dart';
import 'package:pulsign_app/model/show_media/config/real_estate_model.dart';
import 'package:pulsign_app/service/event_service.dart';
import 'package:pulsign_app/model/show_media/config/countdown_model.dart';
import 'package:pulsign_app/model/show_media/config/menu/menu_model.dart';
import 'package:pulsign_app/model/show_media/config/qr_code_model.dart';
import 'package:pulsign_app/model/show_media/config/text_image_model.dart';
import 'package:pulsign_app/model/show_media/config/text_model.dart';
import 'package:pulsign_app/model/show_media/config/vehicle_ads_model.dart';
import 'package:pulsign_app/model/show_media/config/weather/weather_model.dart';
import 'package:pulsign_app/model/show_media/manifest/device_manifest_model.dart';
import 'package:pulsign_app/model/show_media/manifest/playlist_item_model.dart';
import 'package:pulsign_app/service/media_sync_service.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Conteneur pour Player et VideoController de media_kit
class VideoPlayerBundle {
  final Player player;
  final VideoController controller;

  VideoPlayerBundle(this.player, this.controller);

  Future<void> dispose() async {
    await player.dispose();
  }
}

class PlaylistViewModel extends ChangeNotifier {
  final DeviceManifest manifest;
  final MediaSyncService _mediaSyncService = MediaSyncService();

  /// Gate partagé entre toutes les instances : garantit que le dispose des
  /// anciens Player est terminé avant que le nouveau preloadAll() crée de
  /// nouveaux Player (évite le crash DEAD_OBJECT du décodeur H264).
  static Future<void> _disposeGate = Future.value();

  List<PlaylistItem> items = [];
  int currentIndex = 0;
  Timer? timer;
  Timer? _prePlayTimer;
  bool isReady = false;
  String preloadStatus = 'Initialisation...';

  Map<int, VideoPlayerBundle> videoControllers = {};
  final Map<int, String> _loadedVideoPaths = {};
  /// En mode wall, défini par WallPlaylistViewmodel avant le preload.
  /// Utilisé pour limiter le décodage des images à la taille du viewport.
  Size? resizeTarget;

  int preloadCurrentIndex = 0;
  int preloadTotal = 0;

  Map<int, String> imagePaths = {};
  Map<int, ImageProvider> imageProviders = {};
  Map<int, String> qrCodeImagePaths = {};
  Map<int, ImageProvider> qrCodeImageProviders = {};
  Map<int, TextModel> textModel = {};
  Map<int, TextImageModel> textImageModels = {};
  Map<int, QrCodeModel> qrCodeModels = {};
  Map<int, ClockModel> clockModels = {};
  Map<int, CountdownModel> countdownModels = {};
  Map<int, MenuModel> menuModels = {};
  Map<int, String> menuBgImagePaths = {};
  Map<int, ImageProvider> menuBgImageProviders = {};
  Map<int, String> menuTitleImagePaths = {};
  Map<int, ImageProvider> menuTitleImageProviders = {};
  Map<int, Map<int, String>> menuIconPaths = {};
  Map<int, Map<int, ImageProvider>> menuIconProviders = {};
  Map<int, WeatherModel> weatherModels = {};
  Map<int, VehicleAdsModel> vehicleAdsModels = {};
  Map<int, String> vehicleAdsImagePaths = {};
  Map<int, ImageProvider> vehicleAdsImageProviders = {};
  Map<int, RealEstateModel> realEstateModels = {};
  Map<int, String> realEstateImagePaths = {};
  Map<int, ImageProvider> realEstateImageProviders = {};

  PlaylistItem? get currentItem =>
      items.isNotEmpty ? items[currentIndex] : null;
  VideoController? get currentVideoController =>
      videoControllers[currentIndex]?.controller;
  String? get currentImagePath => imagePaths[currentIndex];
  ImageProvider? get currentImageProvider => imageProviders[currentIndex];
  TextModel? get currentTextModel => textModel[currentIndex];
  TextImageModel? get currentTextImageModel => textImageModels[currentIndex];
  QrCodeModel? get currentQrCodeModel => qrCodeModels[currentIndex];
  String? get currentQrCodeImagePath => qrCodeImagePaths[currentIndex];
  ImageProvider? get currentQrCodeImageProvider =>
      qrCodeImageProviders[currentIndex];
  ClockModel? get currentClockModel => clockModels[currentIndex];
  CountdownModel? get currentCountdownModel => countdownModels[currentIndex];
  MenuModel? get currentMenuModel => menuModels[currentIndex];
  String? get currentMenuBgImagePath => menuBgImagePaths[currentIndex];
  ImageProvider? get currentMenuBgImageProvider =>
      menuBgImageProviders[currentIndex];
  String? get currentMenuTitleImagePath => menuTitleImagePaths[currentIndex];
  ImageProvider? get currentMenuTitleImageProvider =>
      menuTitleImageProviders[currentIndex];
  Map<int, String>? get currentMenuIconPath => menuIconPaths[currentIndex];
  Map<int, ImageProvider>? get currentMenuIconProviders =>
      menuIconProviders[currentIndex];
  WeatherModel? get currentWeatherModel => weatherModels[currentIndex];
  VehicleAdsModel? get currentVehicleAdsModel => vehicleAdsModels[currentIndex];
  String? get currentVehicleAdsImagePath => vehicleAdsImagePaths[currentIndex];
  ImageProvider? get currentVehicleAdsImageProvider =>
      vehicleAdsImageProviders[currentIndex];
  RealEstateModel? get currentRealEstateModel => realEstateModels[currentIndex];
  String? get currentRealEstateImagePath => realEstateImagePaths[currentIndex];
  ImageProvider? get currentRealEstateImageProvider =>
      realEstateImageProviders[currentIndex];

  PlaylistViewModel(this.manifest) {
    initPlaylist();
  }

  void initPlaylist() {
    final playlist = manifest.playlist;
    if (playlist == null) return;

    items = playlist.items.where((item) => item.enabled).toList()
      ..sort((a, b) => a.position.compareTo(b.position));
  }

  Future<void> preloadAll(BuildContext context) async {
    // Attend que les Player de l'ancienne instance soient entièrement libérés
    // avant d'en créer de nouveaux (évite le crash DEAD_OBJECT du décodeur H264).
    await _disposeGate;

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
        events.log('Preload erreur: ${items[i].type} (index $i): $e\n$stack');
      }
    }

    final cache = PaintingBinding.instance.imageCache;
    events.log(
      'Preload terminé - Cache: ${cache.currentSize}/${cache.maximumSize} images, '
      '${(cache.currentSizeBytes / 1024 / 1024).toStringAsFixed(1)}/${cache.maximumSizeBytes ~/ 1024 ~/ 1024} MB',
    );

    if (items.isNotEmpty) {
      await playCurrentItem();
      startTimer();
    }

    isReady = true;
    notifyListeners();
  }

  /// Précharge un item de la playlist
  Future<void> preloadItem(
    BuildContext context,
    int index,
    PlaylistItem item,
  ) async {
    switch (item.type) {
      case 'text':
        textModel[index] = TextModel.fromJson(item.config);

      case 'countdown':
        countdownModels[index] = CountdownModel.fromJson(item.config);

      case 'clock':
        clockModels[index] = ClockModel.fromJson(item.config);

      case 'qrcode':
        await _preloadQrCode(context, index, item);

      case 'text_image':
        await _preloadTextImage(context, index, item);

      case 'image':
        await _preloadImage(context, index, item);

      case 'video':
        await _preloadVideo(index, item);

      case 'menu':
        await _preloadMenu(context, index, item);

      case 'weather':
        await _preloadWeather(context, index, item);

      case 'vehicle_ads':
        await _preloadVehicleAds(context, index, item);

      case 'real_estate':
        await _preloadRealEstate(context, index, item);
    }
  }

  Future<void> _preloadQrCode(
    BuildContext context,
    int index,
    PlaylistItem item,
  ) async {
    final model = QrCodeModel.fromJson(item.config);
    final qrPainter = QrPainter(
      data: model.data,
      version: QrVersions.auto,
      gapless: true,
    );
    model.qrImage = await qrPainter.toImage(1000);
    qrCodeModels[index] = model;

    if (model.hasMedia && context.mounted) {
      final url = item.config?['qr_image_url'] as String?;
      if (url != null) {
        await _preloadMedia(
          context: context,
          index: index,
          url: url,
          type: 'qrcode',
          isVideo: model.isVideo,
          onImageLoaded: (path, provider) {
            qrCodeImagePaths[index] = path;
            if (provider != null) qrCodeImageProviders[index] = provider;
          },
        );
      }
    }
  }

  Future<void> _preloadTextImage(
    BuildContext context,
    int index,
    PlaylistItem item,
  ) async {
    final model = TextImageModel.fromJson(item.config);
    textImageModels[index] = model;

    final url = item.config?['mediaUrl'] as String?;
    if (url != null) {
      await _preloadMedia(
        context: context,
        index: index,
        url: url,
        type: 'text_image',
        isVideo: model.isVideo,
        onImageLoaded: (path, provider) {
          imagePaths[index] = path;
          if (provider != null) imageProviders[index] = provider;
        },
      );
    }
  }

  Future<void> _preloadImage(
    BuildContext context,
    int index,
    PlaylistItem item,
  ) async {
    final url = item.config?['mediaUrl'] as String?;
    if (url != null) {
      await _preloadMedia(
        context: context,
        index: index,
        url: url,
        type: 'image',
        isVideo: false,
        onImageLoaded: (path, provider) {
          imagePaths[index] = path;
          if (provider != null) imageProviders[index] = provider;
        },
      );
    }
  }

  Future<void> _preloadVideo(int index, PlaylistItem item) async {
    final url = item.config?['mediaUrl'] as String?;
    if (url == null) return;

    final filename = _mediaSyncService.getFileNameFromUrl(url);
    final path = await _mediaSyncService.getLocalPath('video', filename);
    final file = File(path);

    if (await file.exists()) {
      final processedFile = await preprocessVideoFile(file, index);

      if (_loadedVideoPaths[index] == processedFile.path &&
          videoControllers.containsKey(index)) {
        return; // même fichier déjà chargé, pas de réinitialisation
      }

      final controller = await _initVideoController(processedFile, 'video', index);
      if (controller != null) {
        videoControllers[index]?.dispose();
        videoControllers[index] = controller;
        _loadedVideoPaths[index] = processedFile.path;
      }
    }
  }

  /// Override dans une sous-classe pour pré-traiter la vidéo avant lecture.
  /// Par défaut retourne le fichier original inchangé.
  Future<File> preprocessVideoFile(File file, int index) async => file;

  /// Initialise un VideoPlayerBundle (Player + VideoController) avec timeout et gestion d'erreur
  /// Retourne null si l'initialisation échoue
  /// Active ou désactive le HW decoder d'un player.
  /// On utilise [hwdec=no] pour les players en attente (libère le slot HW)
  /// et [hwdec=mediacodec-copy] uniquement pour le player actif.
  Future<void> setPlayerHwdec(Player player, String hwdec) async {
    if (player.platform is NativePlayer) {
      final native = player.platform as NativePlayer;
      await native.setProperty('hwdec', hwdec);
    }
  }

  Future<VideoPlayerBundle?> _initVideoController(
    File file,
    String type,
    int index,
  ) async {
    final player = Player();
    // Pendant le preload, on utilise hwdec=no pour ne pas allouer de slot HW decoder.
    // La TV a une limite de ~2-3 décodeurs HW simultanés ; si on les alloue tous
    // au preload, le système reclaim les slots et cause des saccades.
    // Le HW decoder sera activé (mediacodec-copy) uniquement quand le player devient actif.
    if (player.platform is NativePlayer) {
      final native = player.platform as NativePlayer;
      await native.setProperty('hwdec', 'no');
      await native.setProperty('hwdec-codecs', 'h264,hevc,vp9,av1');
      await native.setProperty('video-latency-hacks', 'yes');
      await native.setProperty('aid', 'no');
      events.log('[$type:$index] préchargé (hwdec=no)');
    } else {
      events.log('[$type:$index] NativePlayer non disponible, hwdec non appliqué');
    }
    final controller = VideoController(
      player,
      configuration: const VideoControllerConfiguration(
        enableHardwareAcceleration: true,
        width: 1920,
        height: 1080,
      ),
    );
    try {
      await player
          .open(Media(file.path), play: false)
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              throw TimeoutException(
                'Video initialization timeout: ${file.path}',
              );
            },
          );
      await player.setPlaylistMode(PlaylistMode.single);
      return VideoPlayerBundle(player, controller);
    } catch (e) {
      events.log('Erreur init vidéo [$type:$index]: $e');
      try {
        await player.dispose();
      } catch (_) {}
      return null;
    }
  }

  /// Crée un ImageProvider pour un fichier local.
  /// En mode wall (resizeTarget != null), utilise ResizeImage pour limiter
  /// le décodage à la taille du viewport et économiser la RAM.
  ImageProvider _makeProvider(File file) {
    final target = resizeTarget;
    if (target != null) {
      return ResizeImage(
        FileImage(file),
        width: target.width.round(),
        height: target.height.round(),
        policy: ResizeImagePolicy.fit,
      );
    }
    return FileImage(file);
  }

  Future<void> _preloadMedia({
    required BuildContext context,
    required int index,
    required String url,
    required String type,
    required bool isVideo,
    required void Function(String path, ImageProvider? provider) onImageLoaded,
  }) async {
    final filename = _mediaSyncService.getFileNameFromUrl(url);
    final path = await _mediaSyncService.getLocalPath(type, filename);
    final file = File(path);

    if (!await file.exists()) return;

    if (isVideo) {
      final controller = await _initVideoController(file, type, index);
      if (controller != null) {
        videoControllers[index] = controller;
      }
    } else if (context.mounted) {
      final provider = _makeProvider(file);
      try {
        await precacheImage(provider, context);
        onImageLoaded(path, provider);
      } catch (e) {
        events.log('Erreur precache image [$type:$index] (format non supporté ?): $e');
        onImageLoaded(path, null);
      }
    }
  }

  Future<void> _preloadMenu(
    BuildContext context,
    int index,
    PlaylistItem item,
  ) async {
    final model = MenuModel.fromJson(item.config);
    menuModels[index] = model;

    if (model.hasBgMedia) {
      await _preloadMedia(
        context: context,
        index: index,
        url: model.bgMediaUrl!,
        type: 'menu',
        isVideo: model.isBgVideo,
        onImageLoaded: (path, provider) {
          menuBgImagePaths[index] = path;
          if (provider != null) menuBgImageProviders[index] = provider;
        },
      );
    }

    if (model.hasTitleImage) {
      final filename = _mediaSyncService.getFileNameFromUrl(
        model.titleImageUrl!,
      );
      final path = await _mediaSyncService.getLocalPath('menu', filename);
      final file = File(path);
      if (await file.exists() && context.mounted) {
        final provider = _makeProvider(file);
        await precacheImage(provider, context);
        menuTitleImagePaths[index] = path;
        menuTitleImageProviders[index] = provider;
      }
    }

    menuIconPaths[index] = {};
    menuIconProviders[index] = {};
    for (int i = 0; i < model.data.length; i++) {
      if (model.data[i].hasIcon) {
        final filename = _mediaSyncService.getFileNameFromUrl(
          model.data[i].iconUrl!,
        );
        final path = await _mediaSyncService.getLocalPath('menu', filename);
        final file = File(path);
        if (await file.exists() && context.mounted) {
          final provider = _makeProvider(file);
          await precacheImage(provider, context);
          menuIconPaths[index]![i] = path;
          menuIconProviders[index]![i] = provider;
        }
      }
    }
  }

  Future<void> _preloadWeather(
    BuildContext context,
    int index,
    PlaylistItem item,
  ) async {
    final model = WeatherModel.fromJson(item.config);
    weatherModels[index] = model;

    if (!context.mounted) return;

    final urls = <String>[];
    if (model.iconUrl.isNotEmpty) {
      urls.add(model.iconUrl.replaceAll('@2x', '@4x'));
    }

    for (final day in model.forecast) {
      if (day.iconUrl.isNotEmpty) {
        urls.add(day.iconUrl);
      }
    }

    await Future.wait(
      urls.map((url) async {
        try {
          await precacheImage(NetworkImage(url), context);
        } catch (e) {
          events.log('Erreur precache weather icon: $e');
        }
      }),
    );
  }

  Future<void> _preloadVehicleAds(
    BuildContext context,
    int index,
    PlaylistItem item,
  ) async {
    final model = VehicleAdsModel.fromJson(item.config);
    vehicleAdsModels[index] = model;

    if (model.hasImage) {
      final filename = _mediaSyncService.getFileNameFromUrl(model.imageUrl!);
      final path = await _mediaSyncService.getLocalPath(
        'vehicle_ads',
        filename,
      );
      final file = File(path);
      if (await file.exists() && context.mounted) {
        final provider = _makeProvider(file);
        await precacheImage(provider, context);
        vehicleAdsImagePaths[index] = path;
        vehicleAdsImageProviders[index] = provider;
      }
    }
  }

  Future<void> _preloadRealEstate(
    BuildContext context,
    int index,
    PlaylistItem item,
  ) async {
    final model = RealEstateModel.fromJson(item.config);
    realEstateModels[index] = model;

    if (model.hasImage) {
      final filename = _mediaSyncService.getFileNameFromUrl(model.imageUrl!);
      final path = await _mediaSyncService.getLocalPath(
        'real_estate',
        filename,
      );
      final file = File(path);
      if (await file.exists() && context.mounted) {
        final provider = _makeProvider(file);
        await precacheImage(provider, context);
        realEstateImagePaths[index] = path;
        realEstateImageProviders[index] = provider;
      }
    }
  }

  Future<void> playCurrentItem() async {
    final type = currentItem?.type;

    final hasVideo =
        type == 'video' ||
        (type == 'text_image' &&
            textImageModels[currentIndex]?.isVideo == true) ||
        (type == 'qrcode' && qrCodeModels[currentIndex]?.isVideo == true) ||
        (type == 'menu' && menuModels[currentIndex]?.isBgVideo == true);

    if (hasVideo) {
      final bundle = videoControllers[currentIndex];
      if (bundle != null) {
        // Premier lancement : le player n'est pas encore pré-chauffé, on active HW maintenant.
        await setPlayerHwdec(bundle.player, 'mediacodec-copy');
        await bundle.player.seek(Duration.zero);
        bundle.player.play();
        while (!bundle.player.state.playing) {
          await Future.delayed(Duration(milliseconds: 10));
        }
        await Future.delayed(Duration(milliseconds: 100));
      }
    }

    // Pré-chauffer le suivant après le frame courant (différé si item non-video
    // pour ne pas concurrencer le rendu de l'image avec l'init HW decoder).
    Future.delayed(
      hasVideo ? Duration.zero : const Duration(milliseconds: 300),
      () => preWarmNext(currentIndex),
    );
  }

  /// Active le HW decoder + seek(0) du prochain item vidéo en tâche de fond.
  /// Appelé dès qu'une vidéo commence à jouer, pour que la transition suivante
  /// soit instantanée (aucune initialisation à attendre au moment du switch).
  void preWarmNext(int fromIndex) {
    if (items.isEmpty) return;
    final nextIdx = (fromIndex + 1) % items.length;
    final nextBundle = videoControllers[nextIdx];
    if (nextBundle == null) return;
    Future(() async {
      await setPlayerHwdec(nextBundle.player, 'mediacodec-copy');
      await nextBundle.player.seek(Duration.zero);
    });
  }

  void startTimer() {
    timer?.cancel();
    _prePlayTimer?.cancel();

    final durationMs = items[currentIndex].duration * 1000;

    // Démarrer la vidéo suivante 1.5s avant la transition pour qu'elle soit
    // déjà en lecture quand on swap le widget. Zéro opération MediaCodec au
    // moment du switch = pas de vsync toggle sur MediaTek.
    if (durationMs > 2000) {
      _prePlayTimer = Timer(
        Duration(milliseconds: durationMs - 1500),
        _prePlayNextItem,
      );
    }

    timer = Timer(Duration(milliseconds: durationMs), nextItem);
  }

  /// Démarre la lecture de la prochaine vidéo en avance (cachée sous le widget courant).
  void _prePlayNextItem() {
    final nextIndex = (currentIndex + 1) % items.length;
    final nextType = items[nextIndex].type;

    final hasVideo =
        nextType == 'video' ||
        (nextType == 'text_image' &&
            textImageModels[nextIndex]?.isVideo == true) ||
        (nextType == 'qrcode' && qrCodeModels[nextIndex]?.isVideo == true) ||
        (nextType == 'menu' && menuModels[nextIndex]?.isBgVideo == true);

    if (!hasVideo) return;

    final bundle = videoControllers[nextIndex];
    if (bundle == null) return;

    bundle.player.seek(Duration.zero);
    bundle.player.play();
    events.log('Pre-play vidéo index $nextIndex (1.5s avant transition)');
  }

  void nextItem() async {
    _prePlayTimer?.cancel();

    final prevIndex = currentIndex;
    final nextIndex = (currentIndex + 1) % items.length;
    final nextType = items[nextIndex].type;

    final hasVideo =
        nextType == 'video' ||
        (nextType == 'text_image' &&
            textImageModels[nextIndex]?.isVideo == true) ||
        (nextType == 'qrcode' && qrCodeModels[nextIndex]?.isVideo == true) ||
        (nextType == 'menu' && menuModels[nextIndex]?.isBgVideo == true);

    if (hasVideo) {
      final bundle = videoControllers[nextIndex];
      if (bundle != null && !bundle.player.state.playing) {
        // Pre-play n'a pas eu le temps de se déclencher (durée trop courte),
        // démarrage immédiat.
        await bundle.player.seek(Duration.zero);
        bundle.player.play();
      }
    }

    // Swap : le widget affiche la nouvelle vidéo (déjà en lecture via pre-play).
    currentIndex = nextIndex;
    notifyListeners();

    // Libérer le HW decoder de l'ancien player après la transition.
    Future.delayed(const Duration(milliseconds: 500), () async {
      final oldBundle = videoControllers[prevIndex];
      if (oldBundle != null) {
        oldBundle.player.pause();
        await setPlayerHwdec(oldBundle.player, 'no');
        await oldBundle.player.seek(Duration.zero);
      }
    });

    preWarmNext(nextIndex);
    startTimer();
  }

  @override
  void dispose() {
    timer?.cancel();
    _prePlayTimer?.cancel();
    if (videoControllers.isNotEmpty) {
      final toDispose = Map.of(videoControllers);
      videoControllers.clear();
      _disposeGate = Future.wait(
        toDispose.values.map((b) => b.dispose()),
      ).catchError((_) => <void>[]);
    }
    super.dispose();
  }
}
