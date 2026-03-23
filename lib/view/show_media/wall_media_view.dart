import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:pulsign_app/viewmodel/show_media/wall_playlist_viewmodel.dart';
import 'package:pulsign_app/widgets/show_media/modules/clock_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/countdown_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/image_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/menu_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/qr_code_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/real_estate_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/text_image_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/text_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/vehicle_ads_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/video_module.dart';
import 'package:pulsign_app/widgets/show_media/modules/weather_module.dart';
import 'package:pulsign_app/widgets/show_media/wall/wall_viewport_wrapper.dart';

class WallMediaView extends StatefulWidget {
  const WallMediaView({super.key});

  @override
  State<WallMediaView> createState() => _WallMediaViewState();
}

class _WallMediaViewState extends State<WallMediaView> {
  bool preloadStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!preloadStarted) {
      preloadStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final vm = context.read<WallPlaylistViewmodel>();
          vm.preloadAll(context);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Selector<
      WallPlaylistViewmodel,
      ({
        bool isReady,
        int currentIndex,
        WallPlaylistState wallState,
        bool bypassWrapper,
        int preloadCurrentIndex,
        int preloadTotal,
        String preloadStatus,
        String? initializationMessage,
      })
    >(
      selector: (_, vm) => (
        isReady: vm.isReady,
        currentIndex: vm.currentIndex,
        wallState: vm.wallState,
        bypassWrapper: vm.currentVideoBypassesWrapper,
        preloadCurrentIndex: vm.preloadCurrentIndex,
        preloadTotal: vm.preloadTotal,
        preloadStatus: vm.preloadStatus,
        initializationMessage: vm.initializationMessage,
      ),
      builder: (context, data, child) {
        if (!data.isReady) {
          return _buildLoadingScreen(
            data.wallState,
            data.preloadCurrentIndex,
            data.preloadTotal,
            data.preloadStatus,
            data.initializationMessage,
          );
        }

        final vm = context.read<WallPlaylistViewmodel>();
        final currentItem = vm.currentItem;

        if (currentItem == null) {
          return _buildNoContentScreen();
        }

        final content = _buildContent(vm, currentItem, data.currentIndex);

        // Vidéo PER_DEVICE ou FULL_WALL croppée : s'affiche sans WallViewportWrapper
        if (data.bypassWrapper) return content;

        return WallViewportWrapper(
          rows: vm.wall.rows,
          columns: vm.wall.columns,
          alignment: vm.viewportAlignment,
          child: content,
        );
      },
    );
  }

  Widget _buildLoadingScreen(
    WallPlaylistState state,
    int current,
    int total,
    String preloadStatus,
    String? initializationMessage,
  ) {
    String message;
    switch (state) {
      case WallPlaylistState.preloading:
        message = 'Chargement des médias...';
        break;
      case WallPlaylistState.waitingSync:
        message = 'En attente des autres écrans...';
        break;
      case WallPlaylistState.error:
        message = 'Erreur de synchronisation';
        break;
      default:
        message = 'Chargement...';
    }

    final displayMessage = initializationMessage ?? message;
    final isWaitingNetwork = initializationMessage != null &&
        initializationMessage.startsWith('Veuillez vous connecter');
    final showSpinner =
        state != WallPlaylistState.error && !isWaitingNetwork;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SvgPicture.asset('assets/images/PULSIGN_LogoBlanc.svg', height: 50),
          const SizedBox(height: 52),
          if (showSpinner)
            const CircularProgressIndicator(color: Colors.white),
          const SizedBox(height: 20),
          Text(
            displayMessage,
            style: const TextStyle(color: Colors.white, fontSize: 18),
          ),
          if (total > 0 && initializationMessage == null) ...[
            const SizedBox(height: 8),
            Text(
              '${(current / total * 100).round()}%',
              style: const TextStyle(color: Colors.white54, fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNoContentScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SvgPicture.asset('assets/images/PULSIGN_LogoBlanc.svg'),
          SizedBox(height: 52),
          Text(
            'Aucun contenu disponible',
            style: TextStyle(color: Colors.white, fontSize: 50),
          ),
          SizedBox(height: 20),
          Text(
            'Accédez au backoffice pour ajouter du contenu à votre playlist.',
            style: TextStyle(color: Colors.white, fontSize: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    WallPlaylistViewmodel vm,
    dynamic currentItem,
    int index,
  ) {
    switch (currentItem.type) {
      case 'image':
        return ImageModule(
          key: ValueKey(index),
          item: currentItem,
          imagePath: vm.currentImagePath,
          imageProvider: vm.currentImageProvider,
        );
      case 'video':
        return VideoModule(
          key: ValueKey(index),
          item: currentItem,
          controller: vm.currentVideoController,
        );
      case 'text':
        return TextModule(key: ValueKey(index), data: vm.currentTextModel!);
      case 'text_image':
        return TextImageModule(
          key: ValueKey(index),
          data: vm.currentTextImageModel!,
          imagePath: vm.currentImagePath,
          imageProvider: vm.currentImageProvider,
          videoController: vm.currentVideoController,
        );
      case 'qrcode':
        return QrCodeModule(
          key: ValueKey(index),
          data: vm.currentQrCodeModel!,
          imagePath: vm.currentQrCodeImagePath,
          imageProvider: vm.currentQrCodeImageProvider,
          videoController: vm.currentVideoController,
        );
      case 'clock':
        return ClockModule(
          key: ValueKey(index),
          timezone: vm.currentClockModel!.timezone,
          fontFamily: vm.currentClockModel!.fontFamily,
        );
      case 'countdown':
        return CountdownModule(
          key: ValueKey(index),
          data: vm.currentCountdownModel!,
        );
      case 'menu':
        return MenuModule(
          key: ValueKey(index),
          data: vm.currentMenuModel!,
          iconPaths: vm.currentMenuIconPath ?? {},
          iconProviders: vm.currentMenuIconProviders,
          titleImagePath: vm.currentMenuTitleImagePath,
          titleImageProvider: vm.currentMenuTitleImageProvider,
          bgImagePath: vm.currentMenuBgImagePath,
          bgImageProvider: vm.currentMenuBgImageProvider,
          bgVideoController: vm.currentVideoController,
        );
      case 'weather':
        return WeatherModule(
          key: ValueKey(index),
          data: vm.currentWeatherModel!,
        );
      case 'vehicle_ads':
        return VehicleAdsModule(
          key: ValueKey(index),
          data: vm.currentVehicleAdsModel!,
          imagePath: vm.currentVehicleAdsImagePath,
          imageProvider: vm.currentVehicleAdsImageProvider,
        );
      case 'real_estate':
        return RealEstateModule(
          key: ValueKey(index),
          data: vm.currentRealEstateModel!,
          imagePath: vm.currentRealEstateImagePath,
          imageProvider: vm.currentRealEstateImageProvider,
        );

      /// AJOUTER PLUS TARD SI BESOIN

      default:
        return Center(
          child: Text(
            'Type "${currentItem.type}" non supporté',
            style: const TextStyle(color: Colors.white, fontSize: 24),
          ),
        );
    }
  }
}
