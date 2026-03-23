import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:pulsign_app/service/event_service.dart';
import 'package:pulsign_app/viewmodel/enrollment_activation/device_viewmodel.dart';
import 'package:pulsign_app/viewmodel/show_media/playlist_viewmodel.dart';
import 'package:pulsign_app/widgets/enrollment_activation/device/device_activated_screen.dart';
import 'package:pulsign_app/widgets/show_media/loading_screen/no_content_screen.dart';
import 'package:pulsign_app/view/show_media/show_media_view.dart';
import 'package:pulsign_app/viewmodel/show_media/wall_playlist_viewmodel.dart';
import 'package:pulsign_app/view/show_media/wall_media_view.dart';
import 'package:pulsign_app/widgets/notification_banner.dart';

const _deviceChannel = MethodChannel('com.pulsign/device_features');

class DeviceView extends StatefulWidget {
  final DeviceViewModel deviceVM;

  const DeviceView({super.key, required this.deviceVM});

  @override
  State<DeviceView> createState() => _DeviceViewState();
}

class _DeviceViewState extends State<DeviceView> {
  PlaylistViewModel? _playlistVM;
  WallPlaylistViewmodel? _wallPlaylistVM;
  String? _currentVersion;
  String? _currentOrientation;
  bool _showNotification = false;
  Timer? _notificationTimer;
  String? _promptedUpdateVersion;

  @override
  void initState() {
    super.initState();
    widget.deviceVM.addListener(_onDeviceChanged);
    _updatePlaylistVM();
  }

  @override
  void dispose() {
    widget.deviceVM.removeListener(_onDeviceChanged);
    _playlistVM?.dispose();
    _wallPlaylistVM?.dispose();
    _notificationTimer?.cancel();
    super.dispose();
  }

  void _onDeviceChanged() {
    _updatePlaylistVM();
    _maybeShowUpdateConsentDialog();
    if (mounted) setState(() {});
  }

  Future<void> _maybeShowUpdateConsentDialog() async {
    final pendingUpdate = widget.deviceVM.pendingAppUpdate;
    if (!mounted || pendingUpdate == null) return;
    if (_promptedUpdateVersion == pendingUpdate.version) return;

    _promptedUpdateVersion = pendingUpdate.version;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Mise à jour disponible'),
          content: Text(
            'Une mise à jour ${pendingUpdate.version} est disponible. Voulez-vous l’installer maintenant ?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Plus tard'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Installer'),
            ),
          ],
        );
      },
    );

    widget.deviceVM.resolveInstallConsent(accepted ?? false);
    _promptedUpdateVersion = null;
  }

  void _updatePlaylistVM() {
    final manifest = widget.deviceVM.manifest;

    // Appliquer l'orientation dès qu'on a un manifest, même sans playlist
    if (manifest != null && _currentOrientation != manifest.orientation) {
      events.log('Orientation: $_currentOrientation → ${manifest.orientation}');
      _currentOrientation = manifest.orientation;
      _deviceChannel.invokeMethod('setOrientation', {
        'orientation': manifest.orientation,
      });
    }

    if (manifest == null || !manifest.hasPlaylist) {
      _playlistVM?.dispose();
      _playlistVM = null;
      _wallPlaylistVM?.dispose();
      _wallPlaylistVM = null;
      _currentVersion = null;
      return;
    }

    if (_currentVersion != manifest.version) {
      if (_currentVersion != null) {
        _showNotification = true;
        _notificationTimer?.cancel();
        _notificationTimer = Timer(const Duration(seconds: 4), () {
          _showNotification = false;
          if (mounted) setState(() => _showNotification = false);
        });
      }
      _playlistVM?.dispose();
      _wallPlaylistVM?.dispose();
      _playlistVM = null;
      _wallPlaylistVM = null;

      // Choisir le bon ViewModel selon le mode
      if (manifest.isWallMode &&
          manifest.wall != null &&
          manifest.screenPosition != null) {
        // Mode wall: utiliser WallPlaylistViewmodel
        _wallPlaylistVM = WallPlaylistViewmodel(
          manifest,
          wall: manifest.wall!,
          screenPosition: manifest.screenPosition!,
        );
      } else {
        // Mode screen normal: utiliser PlaylistViewModel
        _playlistVM = PlaylistViewModel(manifest);
      }

      _currentVersion = manifest.version;
    }
  }

  Widget _maybeRotateForPortrait(BuildContext context, Widget child) {
    final manifest = widget.deviceVM.manifest;
    if (manifest?.orientation != 'portrait') return child;

    // Si la rotation OS a fonctionné (AOSP), MediaQuery est déjà portrait → pas besoin de RotatedBox.
    // Sinon (TV HD non-AOSP), l'écran reste landscape → on pivote le contenu côté Flutter.
    final size = MediaQuery.of(context).size;
    if (size.width <= size.height) return child;

    return RotatedBox(quarterTurns: 1, child: child);
  }

  @override
  Widget build(BuildContext context) {
    // Écran de téléchargement prioritaire si un sync est en cours
    final syncTotal = widget.deviceVM.syncTotal;
    final Widget content;
    if (syncTotal > 0) {
      content = _buildDownloadScreen(widget.deviceVM.syncCurrent, syncTotal);
    } else {
      content = switch (widget.deviceVM.state) {
        DeviceState.loading => const DeviceActivatedScreen(),
        DeviceState.ready => _buildReadyScreen(),
        DeviceState.error => const DeviceActivatedScreen(),
        DeviceState.unauthorized => const SizedBox.shrink(),
        DeviceState.initial => const SizedBox.shrink(),
      };
    }

    final updateMessage = widget.deviceVM.appUpdateMessage;

    return Stack(
      fit: StackFit.expand,
      children: [
        _maybeRotateForPortrait(context, content),
        if (_showNotification)
          const NotificationBanner(
            message: 'Playlist modifiée avec succès',
            visible: true,
          ),
        if (updateMessage != null)
          NotificationBanner(
            message: updateMessage,
            visible: true,
            icon: Icons.system_update,
          ),
      ],
    );
  }

  Widget _buildDownloadScreen(int current, int total) {
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;
    final logoHeight = isLandscape ? 50.0 : 40.0;
    final progress = total > 0 ? current / total : 0.0;

    return Column(
      children: [
        const Spacer(flex: 2),
        SvgPicture.asset(
          'assets/images/PULSIGN_LogoBlanc.svg',
          height: logoHeight,
        ),
        const Spacer(flex: 1),
        const CircularProgressIndicator(color: Colors.white),
        const SizedBox(height: 20),
        const Text(
          'Téléchargement des médias',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        const SizedBox(height: 8),
        Text(
          '${(progress * 100).round()}%',
          style: const TextStyle(color: Colors.white54, fontSize: 14),
        ),
        const Spacer(flex: 2),
      ],
    );
  }

  Widget _buildReadyScreen() {
    // Mode wall
    if (_wallPlaylistVM != null) {
      return ChangeNotifierProvider.value(
        value: _wallPlaylistVM!,
        child: WallMediaView(key: ValueKey(_currentVersion)),
      );
    }

    // Mode screen normal
    if (_playlistVM != null) {
      return ChangeNotifierProvider.value(
        value: _playlistVM!,
        child: ShowMediaView(key: ValueKey(_currentVersion)),
      );
    }

    // Aucun contenu
    return const NoContentScreen();
  }
}
