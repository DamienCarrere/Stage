import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:pulsign_app/model/enrollment_activation/device_info_model.dart';
import 'package:pulsign_app/model/enrollment_activation/enrollment_response_model.dart';
import 'package:pulsign_app/repository/enrollment_repository.dart';
import 'package:pulsign_app/service/ably_service.dart';
import 'package:pulsign_app/viewmodel/enrollment_activation/device_viewmodel.dart';

enum EnrollmentState { initializing, loading, noInternet, success, error }

class EnrollmentViewModel extends ChangeNotifier {
  final EnrollmentRepository repository;
  final DeviceViewModel deviceViewModel;

  EnrollmentViewModel(this.repository, this.deviceViewModel) {
    Future.microtask(() async {
      // Tenter de se connecter pendant 10s (le temps que le WiFi démarre)
      bool hasNet = false;
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      do {
        hasNet = await _hasNetwork();
        if (!hasNet && DateTime.now().isBefore(deadline)) {
          await Future.delayed(const Duration(seconds: 2));
        }
      } while (!hasNet && DateTime.now().isBefore(deadline));

      if (!hasNet) {
        state = EnrollmentState.noInternet;
        notifyListeners();
        _retryUntilNetwork();
        return;
      }

      state = EnrollmentState.loading;
      notifyListeners();

      try {
        final hasToken = await deviceViewModel.checkSavedToken();
        if (!hasToken) {
          startEnrollment();
        }
      } catch (_) {
        startEnrollment();
      }
    });
  }

  Future<bool> _hasNetwork() async {
    try {
      final result = await InternetAddress.lookup(
        'google.com',
      ).timeout(const Duration(seconds: 3));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  void _retryUntilNetwork() async {
    while (state == EnrollmentState.noInternet) {
      await Future.delayed(const Duration(seconds: 5));
      if (await _hasNetwork()) {
        state = EnrollmentState.loading;
        notifyListeners();
        try {
          final hasToken = await deviceViewModel.checkSavedToken();
          if (!hasToken) {
            startEnrollment();
          }
        } catch (_) {
          startEnrollment();
        }
        return;
      }
    }
  }

  EnrollmentState state = EnrollmentState.initializing;
  EnrollmentResponse? enrollmentResponse;
  String? errorMessage;
  DeviceInfo? deviceInfo;

  EnrollmentState get currentState => state;
  EnrollmentResponse? get response => enrollmentResponse;
  String? get error => errorMessage;
  DeviceInfo? get device => deviceInfo;

  Future<void> startEnrollment() async {
    state = EnrollmentState.loading;
    errorMessage = null;
    notifyListeners();

    try {
      deviceInfo = await repository.getDeviceInfo();
      await _completeEnrollment();
    } catch (e) {
      state = EnrollmentState.error;
      errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> _completeEnrollment() async {
    try {
      enrollmentResponse = await repository.enrollDevice(deviceInfo!);
      state = EnrollmentState.success;
      notifyListeners();

      _subscribeToAblyChannel(enrollmentResponse!.activationCode);
    } catch (e) {
      state = EnrollmentState.error;
      errorMessage = e.toString();
      notifyListeners();
    }
  }

  void _subscribeToAblyChannel(String activationCode) {
    AblyService.instance.subscribeToGeneralChannel(
      activationCode,
      onDeviceActivated: (message) {
        final data = Map<String, dynamic>.from(message.data as Map);
        _pollingTimer?.cancel();
        deviceViewModel.onDeviceActivated(data);
      },
    );

    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      await _pollActivationStatus(activationCode);
    });
  }

  Timer? _pollingTimer;

  Future<void> _pollActivationStatus(String activationCode) async {
    try {
      final data = await repository.checkActivationStatus(activationCode);
      if (data['status'] == 'active') {
        _pollingTimer?.cancel();
        final payload = {
          ...data['device'] as Map<String, dynamic>,
          'accessToken': data['accessToken'],
          'companies': data['companies'],
          'locale': data['device']?['locale'] ?? 'fr',
          'country': data['device']?['country'] ?? 'FR',
        };
        deviceViewModel.onDeviceActivated(payload);
      }
    } catch (_) {}
  }

  Future<void> reset() async {
    await AblyService.instance.unsubscribeAll();
    state = EnrollmentState.loading;
    _pollingTimer?.cancel();
    _pollingTimer = null;
    enrollmentResponse = null;
    errorMessage = null;
    deviceInfo = null;
    notifyListeners();
  }
}
