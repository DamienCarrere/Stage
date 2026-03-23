import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:package_info_plus/package_info_plus.dart';

class SplashViewModel extends ChangeNotifier {
  String version = '';
  bool isDev = false;
  bool shouldNavigate = false;

  SplashViewModel() {
    _init();
  }

  Future<void> _init() async {
    final info = await PackageInfo.fromPlatform();
    final env = dotenv.env['ENV'] ?? 'PROD';
    version = 'v${info.version}';
    isDev = env.toUpperCase() == 'DEV';
    notifyListeners();

    Timer(const Duration(seconds: 7), () {
      shouldNavigate = true;
      notifyListeners();
    });
  }
}
