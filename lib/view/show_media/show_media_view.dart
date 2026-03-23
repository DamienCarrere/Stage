import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:pulsign_app/viewmodel/show_media/playlist_viewmodel.dart';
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

class ShowMediaView extends StatefulWidget {
  const ShowMediaView({super.key});

  @override
  State<ShowMediaView> createState() => _ShowMediaViewState();
}

class _ShowMediaViewState extends State<ShowMediaView> {
  bool preloadStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!preloadStarted) {
      preloadStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final playlistVM = context.read<PlaylistViewModel>();
          playlistVM.preloadAll(context);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;
    final logoHeight = isLandscape ? 50.0 : 40.0;

    return Selector<PlaylistViewModel, ({bool isReady, int currentIndex})>(
      selector: (_, vm) => (isReady: vm.isReady, currentIndex: vm.currentIndex),
      builder: (context, data, child) {
        if (!data.isReady) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.asset(
                  'assets/images/PULSIGN_LogoBlanc.svg',
                  height: logoHeight,
                ),
                const SizedBox(height: 24),
                const CircularProgressIndicator(color: Colors.white),
              ],
            ),
          );
        }

        final playlistVM = context.read<PlaylistViewModel>();
        final currentItem = playlistVM.currentItem;

        if (currentItem == null) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.asset(
                  'assets/images/PULSIGN_LogoBlanc.svg',
                  height: logoHeight,
                ),
                SizedBox(height: 20),
                Text(
                  'Aucun contenu disponible',
                  style: TextStyle(color: Colors.white, fontSize: 24),
                ),
                SizedBox(height: 8),
                Text(
                  'Accédez au backoffice pour ajouter du contenu à votre playlist.',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
              ],
            ),
          );
        }

        switch (currentItem.type) {
          case 'image':
            return ImageModule(
              key: ValueKey(data.currentIndex),
              item: currentItem,
              imagePath: playlistVM.currentImagePath,
              imageProvider: playlistVM.currentImageProvider,
            );
          case 'video':
            return VideoModule(
              key: ValueKey(data.currentIndex),
              item: currentItem,
              controller: playlistVM.currentVideoController,
            );
          case 'text':
            return TextModule(
              key: ValueKey(data.currentIndex),
              data: playlistVM.currentTextModel!,
            );
          case 'text_image':
            return TextImageModule(
              key: ValueKey(data.currentIndex),
              data: playlistVM.currentTextImageModel!,
              imagePath: playlistVM.currentImagePath,
              imageProvider: playlistVM.currentImageProvider,
              videoController: playlistVM.currentVideoController,
            );
          case 'qrcode':
            return QrCodeModule(
              key: ValueKey(data.currentIndex),
              data: playlistVM.currentQrCodeModel!,
              imagePath: playlistVM.currentQrCodeImagePath,
              imageProvider: playlistVM.currentQrCodeImageProvider,
              videoController: playlistVM.currentVideoController,
            );
          case 'clock':
            return ClockModule(
              key: ValueKey(data.currentIndex),
              timezone: playlistVM.currentClockModel!.timezone,
              fontFamily: playlistVM.currentClockModel!.fontFamily,
            );
          case 'countdown':
            return CountdownModule(
              key: ValueKey(data.currentIndex),
              data: playlistVM.currentCountdownModel!,
            );
          case 'menu':
            return MenuModule(
              key: ValueKey(data.currentIndex),
              data: playlistVM.currentMenuModel!,
              iconPaths: playlistVM.currentMenuIconPath ?? {},
              iconProviders: playlistVM.currentMenuIconProviders,
              titleImagePath: playlistVM.currentMenuTitleImagePath,
              titleImageProvider: playlistVM.currentMenuTitleImageProvider,
              bgImagePath: playlistVM.currentMenuBgImagePath,
              bgImageProvider: playlistVM.currentMenuBgImageProvider,
              bgVideoController: playlistVM.currentVideoController,
            );
          case 'weather':
            return WeatherModule(
              key: ValueKey(data.currentIndex),
              data: playlistVM.currentWeatherModel!,
            );
          case 'vehicle_ads':
            return VehicleAdsModule(
              key: ValueKey(data.currentIndex),
              data: playlistVM.currentVehicleAdsModel!,
              imagePath: playlistVM.currentVehicleAdsImagePath,
              imageProvider: playlistVM.currentVehicleAdsImageProvider,
            );
          case 'real_estate':
            return RealEstateModule(
              key: ValueKey(data.currentIndex),
              data: playlistVM.currentRealEstateModel!,
              imagePath: playlistVM.currentRealEstateImagePath,
              imageProvider: playlistVM.currentRealEstateImageProvider,
            );

          /// AJOUTER PLUS TARD SI BESOIN

          default:
            return Center(
              child: Text(
                'Type "${currentItem.type}" non supporté',
                style: TextStyle(color: Colors.white, fontSize: 24),
              ),
            );
        }
      },
    );
  }
}
