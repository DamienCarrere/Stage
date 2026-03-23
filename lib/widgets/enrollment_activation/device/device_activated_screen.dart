import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class DeviceActivatedScreen extends StatelessWidget {
  const DeviceActivatedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;
    final logoHeight = isLandscape ? 50.0 : 40.0;

    return Column(
      children: [
        const Spacer(flex: 2),
        SvgPicture.asset(
          'assets/images/PULSIGN_LogoBlanc.svg',
          height: logoHeight,
        ),
        const Spacer(flex: 1),
        const CircularProgressIndicator(color: Colors.white),
        const SizedBox(height: 14),
        const Text(
          'Playlist reçue',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Chargement de votre contenu...',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        const Spacer(flex: 2),
      ],
    );
  }
}
