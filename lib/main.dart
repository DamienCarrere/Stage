import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:pulsign_app/repository/device_repository.dart';
import 'package:pulsign_app/repository/enrollment_repository.dart';
import 'package:pulsign_app/service/ably_service.dart';
import 'package:pulsign_app/service/event_service.dart';
import 'package:pulsign_app/view/app_view.dart';
import 'package:pulsign_app/view/splash_view.dart';
import 'package:pulsign_app/viewmodel/splash_viewmodel.dart';
import 'package:pulsign_app/viewmodel/enrollment_activation/device_viewmodel.dart';
import 'package:pulsign_app/viewmodel/enrollment_activation/enrollment_viewmodel.dart';
import 'package:flutter/services.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  // Activer le kiosk mode si device owner
  try {
    const channel = MethodChannel('com.pulsign/device_features');
    await channel.invokeMethod('startKioskMode');
  } catch (_) {
    // Pas device owner, on reste en immersiveSticky
  }
  tz.initializeTimeZones();

  // Augmenter le cache d'images pour éviter les rechargements
  PaintingBinding.instance.imageCache.maximumSize = 500; // 500 images max
  PaintingBinding.instance.imageCache.maximumSizeBytes =
      1024 * 1024 * 1024; // 1 GB

  try {
    await dotenv.load();
  } catch (e) {
    events.error('Erreur chargement .env: $e');
  }

  await EventService.instance.initFile();

  await AblyService.instance.init();
  runApp(
    MultiProvider(
      providers: [
        Provider<EnrollmentRepository>(create: (_) => EnrollmentRepository()),
        Provider<DeviceRepository>(create: (_) => DeviceRepository()),
        ChangeNotifierProvider<DeviceViewModel>(
          create: (context) =>
              DeviceViewModel(context.read<DeviceRepository>()),
        ),
        ChangeNotifierProvider<EnrollmentViewModel>(
          create: (context) => EnrollmentViewModel(
            context.read<EnrollmentRepository>(),
            context.read<DeviceViewModel>(),
          ),
        ),
        ChangeNotifierProvider<SplashViewModel>(
          create: (_) => SplashViewModel(),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pulsign',
      home: Consumer<SplashViewModel>(
        builder: (context, splash, _) =>
            splash.shouldNavigate ? const AppView() : const SplashView(),
      ),
    );
  }
}
