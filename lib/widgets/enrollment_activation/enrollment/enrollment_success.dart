import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../viewmodel/enrollment_activation/enrollment_viewmodel.dart';
import 'dart:async';

class EnrollmentSuccess extends StatefulWidget {
  final EnrollmentViewModel viewModel;
  const EnrollmentSuccess({super.key, required this.viewModel});

  @override
  State<EnrollmentSuccess> createState() => _EnrollmentSuccessState();
}

class _EnrollmentSuccessState extends State<EnrollmentSuccess> {
  late Duration expiresIn;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _updateExpiresIn();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateExpiresIn(),
    );
  }

  void _updateExpiresIn() {
    final response = widget.viewModel.enrollmentResponse!;
    setState(() {
      expiresIn = response.expiresAt.difference(DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final response = widget.viewModel.enrollmentResponse!;
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;

    final logoHeight = isLandscape ? 50.0 : 40.0;
    final cardHorizontalMargin = isLandscape ? 100.0 : 40.0;
    final cardHorizontalPadding = isLandscape ? 50.0 : 24.0;
    final cardVerticalPadding = isLandscape ? 30.0 : 16.0;
    final titleFontSize = isLandscape ? 24.0 : 16.0;
    final titleLetterSpacing = isLandscape ? 6.0 : 3.0;
    final codeFontSize = isLandscape ? 90.0 : 48.0;
    final codeLetterSpacing = isLandscape ? 16.0 : 8.0;
    final instructionFontSize = isLandscape ? 18.0 : 14.0;

    return Column(
      children: [
        const Spacer(flex: 2),

        SvgPicture.asset(
          'assets/images/PULSIGN_LogoBlanc.svg',
          height: logoHeight,
        ),

        const Spacer(flex: 3),

        Container(
          margin: EdgeInsets.symmetric(horizontal: cardHorizontalMargin),
          padding: EdgeInsets.symmetric(
            horizontal: cardHorizontalPadding,
            vertical: cardVerticalPadding,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.2),
              width: 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "CODE D'ACTIVATION",
                style: TextStyle(
                  fontFamily: 'Rubik',
                  fontSize: titleFontSize,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70,
                  fontStyle: FontStyle.italic,
                  letterSpacing: titleLetterSpacing,
                ),
              ),
              SizedBox(height: isLandscape ? 20 : 12),
              Text(
                response.activationCode,
                style: TextStyle(
                  fontFamily: 'Rubik',
                  fontSize: codeFontSize,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: codeLetterSpacing,
                ),
              ),
            ],
          ),
        ),

        const Spacer(flex: 3),

        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isLandscape ? 40 : 24,
          ),
          child: RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: TextStyle(
                fontSize: instructionFontSize,
                color: Colors.white70,
                height: 1.6,
              ),
              children: const [
                TextSpan(text: 'Activez votre écran sur votre compte '),
                TextSpan(
                  text: 'PULSIGN',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                TextSpan(text: '\nen cliquant sur "'),
                TextSpan(
                  text: '+ Ajouter',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                TextSpan(text: '", et saisissez le code'),
              ],
            ),
          ),
        ),

        const Spacer(flex: 2),
      ],
    );
  }

}
