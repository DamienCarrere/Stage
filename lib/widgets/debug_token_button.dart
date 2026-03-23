import 'dart:async';
import 'dart:io';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:restart_app/restart_app.dart';
import 'package:pulsign_app/viewmodel/enrollment_activation/device_viewmodel.dart';
import 'package:pulsign_app/theme/theme.dart';
import 'package:pulsign_app/widgets/wifi_selector_dialog.dart';

class DebugTokenButton extends StatefulWidget {
  const DebugTokenButton({super.key});

  @override
  State<DebugTokenButton> createState() => _DebugTokenButtonState();
}

class _DebugTokenButtonState extends State<DebugTokenButton> {
  static const Duration _holdDuration = Duration(seconds: 3);
  static final String _adminPin = dotenv.env['ADMIN_CODE'] ?? '';

  static const _bgDark = AppTheme.bgDark;
  static const _bgCard = AppTheme.bgCard;
  static const _accent = AppTheme.accent;
  static const _accentLight = AppTheme.accentLight;

  Timer? _holdTimer;
  bool _dialogOpen = false;
  bool _isAdminMode = false;
  bool _isDeviceOwner = false;

  @override
  void initState() {
    super.initState();
    _kioskChannel
        .invokeMethod<bool>('isDeviceOwner')
        .then((v) {
          if (mounted) setState(() => _isDeviceOwner = v ?? false);
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _onPointerDown() {
    if (_dialogOpen) return;
    _holdTimer?.cancel();
    _holdTimer = Timer(_holdDuration, () {
      _showDebugDialog(context);
    });
  }

  void _onPointerUp() {
    _holdTimer?.cancel();
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.select ||
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.gameButtonA ||
        event.logicalKey == LogicalKeyboardKey.arrowUp ||
        event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.contextMenu ||
        event.logicalKey == LogicalKeyboardKey.f1 ||
        event.logicalKey == LogicalKeyboardKey.info) {
      if (event is KeyDownEvent) {
        _onPointerDown();
      } else if (event is KeyUpEvent) {
        _onPointerUp();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Focus(
        onKeyEvent: _onKeyEvent,
        child: Listener(
          onPointerDown: (_) => _onPointerDown(),
          onPointerUp: (_) => _onPointerUp(),
          onPointerCancel: (_) => _onPointerUp(),
          behavior: HitTestBehavior.translucent,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  Future<String> _getIpAddress() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      for (final interface_ in interfaces) {
        for (final addr in interface_.addresses) {
          if (!addr.isLoopback) return addr.address;
        }
      }
    } catch (_) {}
    return 'N/A';
  }

  void _showDebugDialog(BuildContext context) async {
    _dialogOpen = true;
    final deviceViewModel = context.read<DeviceViewModel>();
    final packageInfo = await PackageInfo.fromPlatform();
    final ip = await _getIpAddress();

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: _bgDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const RadialGradient(
              center: Alignment.bottomCenter,
              radius: 1.2,
              colors: [Color(0xFF3D2518), _bgDark],
            ),
            border: Border.all(color: _accent.withValues(alpha: 0.2)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.settings,
                      color: _accentLight,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Menu',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _bgCard,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _accent.withValues(alpha: 0.1)),
                ),
                child: Column(
                  children: [
                    _infoRow(
                      'Version',
                      '${packageInfo.version}${(dotenv.env['ENV'] ?? 'PROD') == 'DEV' ? '-dev' : ''}',
                    ),
                    _divider(),
                    _infoRow('IP', ip),
                    _divider(),
                    _infoRow('État', deviceViewModel.state.name),
                    _divider(),
                    _infoRow('Device', deviceViewModel.deviceUuid ?? 'N/A'),
                    _divider(),
                    _infoRow('Locale', deviceViewModel.locale ?? 'N/A'),
                    _divider(),
                    _infoRow('Token', _truncate(deviceViewModel.accessToken)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _actionButton(
                      icon: Icons.wifi,
                      label: 'WiFi',
                      autofocus: true,
                      onTap: () {
                        Navigator.pop(context);
                        WifiSelectorDialog.show(context);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _actionButton(
                      icon: Icons.restart_alt,
                      label: 'Réinitialiser',
                      destructive: true,
                      onTap: () async {
                        await deviceViewModel.reset();
                        if (context.mounted) Navigator.pop(context);
                        await Restart.restartApp();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (_isDeviceOwner)
                    Expanded(
                      child: _isAdminMode
                          ? _actionButton(
                              icon: Icons.person_outline,
                              label: 'Mode Utilisateur',
                              onTap: () {
                                _exitAdminMode();
                                if (context.mounted) Navigator.pop(context);
                              },
                            )
                          : _actionButton(
                              icon: Icons.admin_panel_settings,
                              label: 'Mode Admin',
                              onTap: () {
                                if (context.mounted) Navigator.pop(context);
                                _showPinDialog(context);
                              },
                            ),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _actionButton(
                      icon: Icons.close,
                      label: 'Fermer',
                      onTap: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _actionButton(
                      icon: Icons.article_outlined,
                      label: 'Logs',
                      onTap: () {
                        Navigator.pop(context);
                        _showLogsDialog(context);
                      },
                    ),
                  ),
                ],
              ),
              if (_isAdminMode) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _actionButton(
                        icon: Icons.settings,
                        label: 'Paramètres',
                        onTap: () {
                          Navigator.pop(context);
                          _kioskChannel.invokeMethod('openSettings');
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _actionButton(
                        icon: Icons.support_agent,
                        label: 'Remote Support',
                        onTap: () {
                          Navigator.pop(context);
                          _kioskChannel.invokeMethod('openApp', {
                            'package': 'com.sand.airsos',
                            'activity': 'com.sand.airsos.ui.SplashActivity',
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ).then((_) => _dialogOpen = false);
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool destructive = false,
    bool autofocus = false,
  }) {
    final color = destructive ? const Color(0xFFCF6679) : _accentLight;
    return _FocusableButton(
      color: color,
      icon: icon,
      label: label,
      onTap: onTap,
      autofocus: autofocus,
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(
                color: _accentLight.withValues(alpha: 0.8),
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Divider(color: _accent.withValues(alpha: 0.2), height: 1);
  }

  String _truncate(String? value) {
    if (value == null) return 'N/A';
    if (value.length <= 20) return value;
    return '${value.substring(0, 20)}...';
  }

  void _showLogsDialog(BuildContext context) async {
    String content = 'Aucun log disponible';
    try {
      final dir = await getExternalStorageDirectory();
      if (dir != null) {
        final file = File('${dir.path}/debug.log');
        if (await file.exists()) {
          final lines = await file.readAsLines();
          final last = lines.length > 300
              ? lines.sublist(lines.length - 300)
              : lines;
          content = last.join('\n');
        }
      }
    } catch (e) {
      content = 'Erreur lecture logs: $e';
    }

    if (!context.mounted) return;

    final scrollController = ScrollController();

    showDialog(
      context: context,
      builder: (ctx) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scrollController.hasClients) {
            scrollController.jumpTo(scrollController.position.maxScrollExtent);
          }
        });
        return Dialog(
          backgroundColor: _bgDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            width: 700,
            height: 500,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const RadialGradient(
                center: Alignment.bottomCenter,
                radius: 1.2,
                colors: [Color(0xFF3D2518), _bgDark],
              ),
              border: Border.all(color: _accent.withValues(alpha: 0.2)),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.article_outlined,
                          color: _accentLight,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Logs',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, color: _accentLight),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Focus(
                    autofocus: true,
                    onKeyEvent: (node, event) {
                      if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
                        return KeyEventResult.ignored;
                      }
                      const step = 80.0;
                      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
                        scrollController.animateTo(
                          (scrollController.offset + step).clamp(
                            0.0,
                            scrollController.position.maxScrollExtent,
                          ),
                          duration: const Duration(milliseconds: 100),
                          curve: Curves.easeOut,
                        );
                        return KeyEventResult.handled;
                      }
                      if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                        scrollController.animateTo(
                          (scrollController.offset - step).clamp(
                            0.0,
                            scrollController.position.maxScrollExtent,
                          ),
                          duration: const Duration(milliseconds: 100),
                          curve: Curves.easeOut,
                        );
                        return KeyEventResult.handled;
                      }
                      return KeyEventResult.ignored;
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _accent.withValues(alpha: 0.1),
                        ),
                      ),
                      padding: const EdgeInsets.all(10),
                      child: Scrollbar(
                        controller: scrollController,
                        child: SingleChildScrollView(
                          controller: scrollController,
                          child: SelectableText(
                            content,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontFamily: 'monospace',
                              height: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ).then((_) => scrollController.dispose());
  }

  void _showPinDialog(BuildContext context) {
    final pinController = TextEditingController();
    final focusNode = FocusNode();

    showDialog(
      context: context,
      builder: (context) {
        Future.delayed(const Duration(milliseconds: 300), () {
          focusNode.requestFocus();
          SystemChannels.textInput.invokeMethod('TextInput.show');
        });
        return Dialog(
          backgroundColor: _bgDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const RadialGradient(
                center: Alignment.bottomCenter,
                radius: 1.2,
                colors: [Color(0xFF3D2518), _bgDark],
              ),
              border: Border.all(color: _accent.withValues(alpha: 0.2)),
            ),
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  color: _accentLight.withValues(alpha: 0.7),
                  size: 32,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Code Admin',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: pinController,
                  focusNode: focusNode,
                  obscureText: true,
                  keyboardType: TextInputType.text,
                  style: const TextStyle(color: Colors.white),
                  cursorColor: _accentLight,
                  decoration: InputDecoration(
                    labelText: 'Code d\'accès',
                    labelStyle: TextStyle(
                      color: _accentLight.withValues(alpha: 0.5),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: _accent.withValues(alpha: 0.3),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: _accentLight),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _actionButton(
                        icon: Icons.close,
                        label: 'Annuler',
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _actionButton(
                        icon: Icons.check,
                        label: 'Valider',
                        onTap: () {
                          if (pinController.text == _adminPin) {
                            Navigator.pop(context);
                            _enterAdminMode();
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static const _kioskChannel = MethodChannel('com.pulsign/device_features');

  void _enterAdminMode() async {
    setState(() => _isAdminMode = true);
    try {
      await _kioskChannel.invokeMethod('stopKioskMode');
    } catch (_) {}
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  void _exitAdminMode() async {
    setState(() => _isAdminMode = false);
    try {
      await _kioskChannel.invokeMethod('startKioskMode');
    } catch (_) {}
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
}

class _FocusableButton extends StatefulWidget {
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool autofocus;

  const _FocusableButton({
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
    this.autofocus = false,
  });

  @override
  State<_FocusableButton> createState() => _FocusableButtonState();
}

class _FocusableButtonState extends State<_FocusableButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autofocus,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.select ||
                event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _focused = true),
        onExit: (_) => setState(() => _focused = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(
                color: _focused
                    ? widget.color
                    : widget.color.withValues(alpha: 0.3),
                width: _focused ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(10),
              color: _focused
                  ? widget.color.withValues(alpha: 0.2)
                  : widget.color.withValues(alpha: 0.05),
            ),
            child: Column(
              children: [
                Icon(widget.icon, color: widget.color, size: 20),
                const SizedBox(height: 4),
                Text(
                  widget.label,
                  style: TextStyle(color: widget.color, fontSize: 11),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
