import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:pulsign_app/viewmodel/enrollment_activation/enrollment_viewmodel.dart';
import 'package:pulsign_app/widgets/enrollment_activation/loading_screen/loading_screen.dart';
import 'package:pulsign_app/widgets/enrollment_activation/enrollment/enrollment_success.dart';
import 'package:pulsign_app/widgets/enrollment_activation/enrollment/enrollment_error.dart';

class EnrollmentView extends StatelessWidget {
  final EnrollmentViewModel enrollmentVM;

  const EnrollmentView({super.key, required this.enrollmentVM});

  @override
  Widget build(BuildContext context) {
    return switch (enrollmentVM.state) {
      EnrollmentState.initializing => const EnrollmentLoading(
        message: 'Initialisation en cours...',
      ),
      EnrollmentState.loading => const EnrollmentLoading(),
      EnrollmentState.noInternet => const _NoInternetScreen(),
      EnrollmentState.success => EnrollmentSuccess(viewModel: enrollmentVM),
      EnrollmentState.error => EnrollmentError(viewModel: enrollmentVM),
    };
  }
}

class _NoInternetScreen extends StatelessWidget {
  const _NoInternetScreen();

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
        const Icon(Icons.wifi_off, size: 48, color: Colors.white70),
        const SizedBox(height: 16),
        const Text(
          'Votre écran n\'est pas connecté à Internet',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Connexion en cours de vérification...',
          style: TextStyle(color: Colors.white54, fontSize: 14),
        ),
        const Spacer(flex: 2),
      ],
    );
  }
}
