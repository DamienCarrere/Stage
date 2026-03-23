import 'dart:async';
import 'package:ably_flutter/ably_flutter.dart' as ably;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:pulsign_app/service/event_service.dart';

class AblyService {
  static AblyService? _instance;
  ably.Realtime? _realtime;
  final List<StreamSubscription<ably.Message>> _subscriptions = [];
  final List<StreamSubscription<ably.Message>> _deviceChannelSubscriptions = [];
  final List<void Function()> _onReconnectedCallbacks = [];

  AblyService._();

  static AblyService get instance {
    _instance ??= AblyService._();
    return _instance!;
  }

  String get _apiKey {
    final env = dotenv.env['ENV'] ?? 'PROD';
    return dotenv.env['${env.toUpperCase()}_ABLY_API_KEY'] ?? '';
  }

  void addOnReconnected(void Function() callback) {
    _onReconnectedCallbacks.add(callback);
  }

  bool removeOnReconnected(void Function() callback) {
    return _onReconnectedCallbacks.remove(callback);
  }

  Future<void> init() async {
    if (_realtime != null) return;

    final clientOptions = ably.ClientOptions(key: _apiKey);
    _realtime = ably.Realtime(options: clientOptions);

    bool wasDisconnected = false;
    _realtime!.connection.on().listen((stateChange) {
      if (stateChange.current == ably.ConnectionState.disconnected ||
          stateChange.current == ably.ConnectionState.suspended) {
        wasDisconnected = true;
      } else if (stateChange.current == ably.ConnectionState.connected &&
          wasDisconnected) {
        wasDisconnected = false;
        events.log('Ably reconnecté');
        for (final cb in _onReconnectedCallbacks) {
          cb();
        }
      }
    });
  }

  ably.Realtime get realtime {
    if (_realtime == null) {
      throw Exception('Erreur, Ably non initialisé');
    }
    return _realtime!;
  }

  ably.RealtimeChannel getChannel(String channelName) {
    return realtime.channels.get(channelName);
  }

  void subscribeToGeneralChannel(
    String activationCode, {
    void Function(ably.Message message)? onDeviceEnrolled,
    void Function(ably.Message message)? onDeviceActivated,
  }) {
    final channel = getChannel('general:$activationCode');

    if (onDeviceEnrolled != null) {
      final subscription = channel
          .subscribe(name: 'device.enrolled')
          .listen(onDeviceEnrolled);
      _subscriptions.add(subscription);
    }

    if (onDeviceActivated != null) {
      final subscription = channel
          .subscribe(name: 'device.activated')
          .listen(onDeviceActivated);
      _subscriptions.add(subscription);
    }
  }

  StreamSubscription<ably.Message> subscribe(
    String channelName,
    String eventName,
    void Function(ably.Message message) callback,
  ) {
    final channel = getChannel(channelName);
    final subscription = channel.subscribe(name: eventName).listen(callback);
    _subscriptions.add(subscription);
    return subscription;
  }

  void subscribeToDeviceChannel(
    String deviceUuid, {
    void Function(ably.Message message)? onManifestUpdated,
    void Function(ably.Message message)? onChannelChanged,
  }) {
    final channel = getChannel('device:$deviceUuid');

    if (onManifestUpdated != null) {
      final subscription = channel
          .subscribe(name: 'manifest.updated')
          .listen(onManifestUpdated);
      _subscriptions.add(subscription);
      _deviceChannelSubscriptions.add(subscription);
    }

    if (onChannelChanged != null) {
      final subscription = channel
          .subscribe(name: 'device.channel_changed')
          .listen(onChannelChanged);
      _subscriptions.add(subscription);
      _deviceChannelSubscriptions.add(subscription);
    }
  }

  Future<void> unsubscribeFromDeviceChannel() async {
    for (final sub in _deviceChannelSubscriptions) {
      _subscriptions.remove(sub);
      await sub.cancel();
    }
    _deviceChannelSubscriptions.clear();
  }

  void subscribeToUpdatesChannel({
    void Function(ably.Message message)? onAppUpdateAvailable,
  }) {
    final channel = getChannel('global:updates');

    if (onAppUpdateAvailable != null) {
      final subscription = channel
          .subscribe(name: 'app.update.available')
          .listen(onAppUpdateAvailable);
      _subscriptions.add(subscription);
    }
  }

  /// Retourne le [StreamSubscription] de `onWallStart` pour que l'appelant
  /// puisse le cancel lui-même (évite les souscriptions dupliquées).
  ///
  /// L'attach du channel a un timeout de 15s pour ne pas bloquer indéfiniment
  /// si Ably n'est pas encore connecté (ex: DNS pas prêt au boot).
  Future<StreamSubscription<ably.Message>?> subscribeToWallChannel(
    int wallId, {
    void Function(ably.Message message)? onWallStart,
    void Function(ably.Message message)? onWallSync,
  }) async {
    final channelName = 'wall:$wallId';
    final channel = getChannel(channelName);

    // Attendre que le channel soit attaché, avec timeout pour ne pas bloquer
    // si Ably n'est pas connecté (DNS pas prêt au boot)
    try {
      await channel.attach().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          events.error('Wall channel attach timeout: $channelName');
        },
      );
    } catch (e) {
      events.log('Wall channel attach error: $e');
    }

    StreamSubscription<ably.Message>? wallStartSubscription;

    if (onWallStart != null) {
      wallStartSubscription = channel
          .subscribe(name: 'wall.sync.start')
          .listen(onWallStart);
      // Ne pas ajouter à _subscriptions : l'appelant gère le cycle de vie
    }

    if (onWallSync != null) {
      final subscription = channel
          .subscribe(name: 'wall.sync.sync')
          .listen(onWallSync);
      _subscriptions.add(subscription);
    }

    return wallStartSubscription;
  }

  Future<void> unsubscribeAll() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _deviceChannelSubscriptions.clear();
  }

  Future<void> close() async {
    await unsubscribeAll();
    await _realtime?.close();
    _realtime = null;
  }
}
