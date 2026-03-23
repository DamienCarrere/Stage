import 'package:ntp/ntp.dart';
import 'package:pulsign_app/service/event_service.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

class NtpService {
  static final NtpService instance = NtpService._internal();
  NtpService._internal();

  int _ntpOffsetMs = 0;
  bool _isSync = false;
  DateTime? _lastSyncTime;
  String? _timezone;
  bool _tzInitialized = false;

  int get ntpOffsetMs => _ntpOffsetMs;
  bool get isSync => _isSync;
  String? get timezone => _timezone;

  void setTimeZone(String? timezone) {
    _timezone = timezone;
    if (timezone != null && !_tzInitialized) {
      tz_data.initializeTimeZones();
      _tzInitialized = true;
    }
  }

  Future<void> sync() async {
    try {
      // 3 requêtes → médiane pour réduire le bruit réseau.
      // pool.ntp.org peut donner des offsets très variables selon le jitter UDP.
      const attempts = 3;
      final offsets = <int>[];
      for (int i = 0; i < attempts; i++) {
        try {
          final offset = await NTP.getNtpOffset(
            localTime: DateTime.now(),
            lookUpAddress: 'pool.ntp.org',
            timeout: const Duration(seconds: 5),
          );
          offsets.add(offset);
        } catch (_) {}
      }
      if (offsets.isEmpty) throw Exception('Toutes les requêtes NTP ont échoué');
      offsets.sort();
      _ntpOffsetMs = offsets[offsets.length ~/ 2]; // médiane
      _isSync = true;
      _lastSyncTime = DateTime.now();
      events.log('NTP sync OK: offset=${_ntpOffsetMs}ms (${offsets.length} mesures: $offsets)');
    } catch (e) {
      events.log('NTP sync error: $e');
      _isSync = false;
    }
  }

  /// Synchronise uniquement si le cache est plus vieux que [minInterval].
  Future<void> syncIfStale({Duration minInterval = const Duration(minutes: 1)}) async {
    if (_lastSyncTime != null &&
        DateTime.now().difference(_lastSyncTime!) < minInterval) {
      return;
    }
    await sync();
  }

  DateTime get nowUtc {
    return DateTime.now().toUtc().add(Duration(milliseconds: _ntpOffsetMs));
  }

  DateTime get nowLocal {
    return DateTime.now().add(Duration(milliseconds: _ntpOffsetMs));
  }

  DateTime get now {
    if (_timezone == null || !_tzInitialized) return nowLocal;
    try {
      final location = tz.getLocation(_timezone!);
      final tzDateTime = tz.TZDateTime.from(nowUtc, location);
      return DateTime(
        tzDateTime.year,
        tzDateTime.month,
        tzDateTime.day,
        tzDateTime.hour,
        tzDateTime.minute,
        tzDateTime.second,
        tzDateTime.millisecond,
      );
    } catch (e) {
      events.error('NTP timezone invalide, fallback local');
      return nowLocal;
    }
  }

  int get nowMs => nowUtc.microsecondsSinceEpoch;

  double get timezoneOffsetHours {
    if (_timezone == null || !_tzInitialized) {
      return DateTime.now().timeZoneOffset.inMinutes / 60.0;
    }
    try {
      final location = tz.getLocation(_timezone!);
      return tz.TZDateTime.now(location).timeZoneOffset.inMinutes / 60.0;
    } catch (e) {
      return DateTime.now().timeZoneOffset.inMinutes / 60.0;
    }
  }
}
