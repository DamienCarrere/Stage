import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:pulsign_app/viewmodel/splash_viewmodel.dart';

class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SplashViewModel>();
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/ActivationPULSIGN_Empty_2.jpg',
            fit: BoxFit.cover,
          ),
          Center(
            child: SvgPicture.asset(
              'assets/images/PULSIGN_LogoBlanc.svg',
              width: 320,
            ),
          ),
          Positioned(
            bottom: 32,
            left: 0,
            right: 0,
            child: _VersionLabel(version: vm.version, isDev: vm.isDev),
          ),
        ],
      ),
    );
  }
}

class _VersionLabel extends StatelessWidget {
  final String version;
  final bool isDev;
  const _VersionLabel({required this.version, required this.isDev});

  @override
  Widget build(BuildContext context) {
    final label = isDev ? 'DEV | $version' : version;
    return Text(
      label,
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        fontFamily: 'Rubik',
      ),
    );
  }
}
