import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class NoContentScreen extends StatelessWidget {
  const NoContentScreen({super.key});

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
      
        const SizedBox(height: 60),
        const Text(
          'Aucun contenu n\'est diffusé',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            'Accédez à votre compte PULSIGN pour programmer vos contenus et démarrer la diffusion dès maintenant.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 16,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const Spacer(flex: 2),
      ],
    );
  }
}
