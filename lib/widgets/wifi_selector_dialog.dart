import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class WifiSelectorDialog extends StatefulWidget {
  const WifiSelectorDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      builder: (context) => const WifiSelectorDialog(),
    );
  }

  @override
  State<WifiSelectorDialog> createState() => _WifiSelectorDialogState();
}

class _WifiSelectorDialogState extends State<WifiSelectorDialog> {
  static const _channel = MethodChannel('com.pulsign/device_features');

  List<Map<String, dynamic>> _networks = [];
  bool _isScanning = false;
  String? _error;
  String _connectedSSID = '';
  bool _wifiEnabled = true;
  bool _togglingWifi = false;

  @override
  void initState() {
    super.initState();
    _loadWifiState();
    _loadCurrent();
    _scan();
  }

  Future<void> _loadWifiState() async {
    try {
      final enabled = await _channel.invokeMethod<bool>('wifiGetEnabled');
      if (mounted) setState(() => _wifiEnabled = enabled ?? true);
    } catch (_) {}
  }

  Future<void> _toggleWifi(bool value) async {
    setState(() => _togglingWifi = true);
    try {
      await _channel.invokeMethod('wifiSetEnabled', {'enabled': value});
      if (mounted) {
        setState(() {
          _wifiEnabled = value;
          if (!value) _networks = [];
        });
        if (value) _scan();
      }
    } catch (_) {} finally {
      if (mounted) setState(() => _togglingWifi = false);
    }
  }

  Future<void> _loadCurrent() async {
    try {
      final ssid = await _channel.invokeMethod<String>('wifiGetCurrent');
      if (mounted) setState(() => _connectedSSID = ssid ?? '');
    } catch (_) {}
  }

  Future<void> _scan() async {
    setState(() {
      _isScanning = true;
      _error = null;
    });

    try {
      final results = await _channel.invokeMethod<List>('wifiScan');
      if (mounted) {
        setState(() {
          _networks = (results ?? []).cast<Map<dynamic, dynamic>>().map((e) => {
            'ssid': e['ssid'] as String,
            'level': e['level'] as int,
            'secure': e['secure'] as bool,
          }).toList();
          _isScanning = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _isScanning = false;
        });
      }
    }
  }

  Future<void> _connect(Map<String, dynamic> network) async {
    final ssid = network['ssid'] as String;
    final secure = network['secure'] as bool;

    String? password;
    if (secure) {
      password = await _showPasswordDialog(ssid);
      if (password == null) return;
    }

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Connexion en cours...'),
          ],
        ),
      ),
    );

    try {
      final success = await _channel.invokeMethod<bool>('wifiConnect', {
        'ssid': ssid,
        'password': password ?? '',
      });

      if (!mounted) return;
      Navigator.pop(context);

      if (success == true) {
        setState(() => _connectedSSID = ssid);
        _showSnackBar('Connecté à $ssid');
      } else {
        _showSnackBar('Échec de connexion à $ssid');
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        _showSnackBar('Erreur: $e');
      }
    }
  }

  Future<String?> _showPasswordDialog(String ssid) {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        Future.delayed(const Duration(milliseconds: 300), () {
          focusNode.requestFocus();
          SystemChannels.textInput.invokeMethod('TextInput.show');
        });
        return AlertDialog(
          title: Text('Connexion à $ssid'),
          content: TextField(
            controller: controller,
            focusNode: focusNode,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Mot de passe',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Connecter'),
            ),
          ],
        );
      },
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  IconData _signalIcon(int level) {
    if (level >= -50) return Icons.signal_wifi_4_bar;
    if (level >= -60) return Icons.network_wifi_3_bar;
    if (level >= -70) return Icons.network_wifi_2_bar;
    return Icons.network_wifi_1_bar;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(_wifiEnabled ? Icons.wifi : Icons.wifi_off),
          const SizedBox(width: 8),
          const Expanded(child: Text('Réseaux WiFi')),
          if (_togglingWifi)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Switch(
              value: _wifiEnabled,
              onChanged: _toggleWifi,
            ),
          if (_wifiEnabled && !_togglingWifi) ...[
            const SizedBox(width: 4),
            if (_isScanning)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _scan,
              ),
          ],
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 300,
        child: _buildContent(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (!_wifiEnabled) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off, size: 48, color: Colors.grey),
            SizedBox(height: 12),
            Text('WiFi désactivé', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 8),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _scan, child: const Text('Réessayer')),
          ],
        ),
      );
    }

    if (_isScanning && _networks.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Recherche des réseaux...'),
          ],
        ),
      );
    }

    if (_networks.isEmpty) {
      return const Center(child: Text('Aucun réseau trouvé'));
    }

    return ListView.builder(
      itemCount: _networks.length,
      itemBuilder: (context, index) {
        final net = _networks[index];
        final ssid = net['ssid'] as String;
        final level = net['level'] as int;
        final secure = net['secure'] as bool;
        final connected = _connectedSSID == ssid;

        return ListTile(
          leading: Icon(
            _signalIcon(level),
            color: connected ? Colors.green : null,
          ),
          title: Text(
            ssid,
            style: TextStyle(
              fontWeight: connected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          subtitle: Text(connected ? 'Connecté' : '$level dBm'),
          trailing: secure ? const Icon(Icons.lock, size: 16) : null,
          onTap: connected ? null : () => _connect(net),
        );
      },
    );
  }
}

