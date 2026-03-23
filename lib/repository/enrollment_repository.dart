import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:pulsign_app/config/api_config.dart';
import 'package:pulsign_app/model/enrollment_activation/enrollment_response_model.dart';
import 'package:pulsign_app/model/enrollment_activation/device_info_model.dart';

class EnrollmentRepository {
  late final Dio dio;

  EnrollmentRepository() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
      ),
    );
  }

  Future<DeviceInfo> getDeviceInfo() async {
    final deviceInfo = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      return DeviceInfo(
        model: androidInfo.model,
        os: 'Android ${androidInfo.version.release}',
        screenResolution: androidInfo.display,
      );
    } else {
      return DeviceInfo(
        model: 'Inconnu',
        os: 'Inconnu',
        screenResolution: 'Inconnu',
      );
    }
  }

  Future<EnrollmentResponse> enrollDevice(DeviceInfo deviceInfo) async {
    final response = await dio.post(
      '/api/device/enroll',
      data: {
        'deviceInfo': {
          'model': deviceInfo.model,
          'os': deviceInfo.os,
          'screenResolution': deviceInfo.screenResolution,
        },
      },
    );

    if (response.statusCode == 201) {
      return EnrollmentResponse.fromJson(response.data);
    } else {
      throw Exception('Echec de l\'enrollment: ${response.statusCode}');
    }
  }

  Future<Map<String, dynamic>> checkActivationStatus(
    String activationCode,
  ) async {
    final response = await dio.post(
      '/api/device/activation',
      data: {'activationCode': activationCode},
    );

    return response.data;
  }
}
