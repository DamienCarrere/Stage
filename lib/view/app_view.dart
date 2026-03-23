import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pulsign_app/viewmodel/enrollment_activation/enrollment_viewmodel.dart';
import 'package:pulsign_app/viewmodel/enrollment_activation/device_viewmodel.dart';
import 'package:pulsign_app/view/enrollment_activation/enrollment_view.dart';
import 'package:pulsign_app/view/device/device_view.dart';
import 'package:pulsign_app/widgets/debug_token_button.dart';

class AppView extends StatefulWidget {
  const AppView({super.key});

  @override
  State<AppView> createState() => _AppViewState();
}

class _AppViewState extends State<AppView> {
  bool _imagePrecached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Précacher l'image de fond UNE SEULE FOIS
    // (didChangeDependencies peut être appelé plusieurs fois)
    if (!_imagePrecached) {
      _imagePrecached = true;
      precacheImage(
        const AssetImage('assets/images/ActivationPULSIGN_Empty_2.jpg'),
        context,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/ActivationPULSIGN_Empty_2.jpg',
            fit: BoxFit.cover,
          ),
          Consumer2<EnrollmentViewModel, DeviceViewModel>(
            builder: (context, enrollmentVM, deviceVM, child) {
              // Si device activé, afficher DeviceView
              if (deviceVM.state != DeviceState.initial) {
                return DeviceView(deviceVM: deviceVM);
              }

              // Sinon, afficher EnrollmentView
              return EnrollmentView(enrollmentVM: enrollmentVM);
            },
          ),
          const DebugTokenButton(),
        ],
      ),
    );
  }
}
