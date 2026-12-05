import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Configuración dinámica de red para MedDetect Flutter Móvil.
/// Permite conectar tanto desde Emulador Android (`10.0.2.2`), Simulador iOS (`localhost`)
/// como desde un teléfono físico en la misma red Wi-Fi (`IP LAN` del servidor),
/// compartiendo exactamente el mismo Backend y PostgreSQL que MedDetect Web.
class ApiConfig extends ChangeNotifier {
  static final ApiConfig instance = ApiConfig._internal();
  ApiConfig._internal();

  static const String _prefsHostKey = 'meddetect_server_host';
  static const String _envHost = String.fromEnvironment('MEDDETECT_HOST', defaultValue: '');

  String _host = _defaultPlatformHost();
  int _corePort = 8000;
  int _aiPort = 8001;
  int _voicePort = 8002;
  bool _initialized = false;

  static String _defaultPlatformHost() {
    if (_envHost.trim().isNotEmpty) {
      return _envHost.trim();
    }
    if (!kIsWeb) {
      try {
        if (Platform.isAndroid) {
          return '10.0.2.2';
        }
      } catch (_) {}
    }
    return 'localhost';
  }

  String get host => _host;
  int get corePort => _corePort;
  int get aiPort => _aiPort;
  int get voicePort => _voicePort;
  bool get isInitialized => _initialized;

  String get coreOrigin => 'http://$_host:$_corePort';
  String get aiOrigin => 'http://$_aiPortHost:$_aiPort';
  String get voiceOrigin => 'http://$_aiPortHost:$_voicePort';

  String get _aiPortHost => _host;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedHost = prefs.getString(_prefsHostKey);
      if (savedHost != null && savedHost.trim().isNotEmpty) {
        _host = _sanitizeHost(savedHost);
      }
    } catch (_) {}
    _initialized = true;
    notifyListeners();
  }

  String _sanitizeHost(String raw) {
    var clean = raw.trim();
    clean = clean.replaceFirst(RegExp(r'^https?://'), '');
    if (clean.contains('/')) {
      clean = clean.split('/').first;
    }
    if (clean.contains(':')) {
      clean = clean.split(':').first;
    }
    return clean.isEmpty ? _defaultPlatformHost() : clean;
  }

  Future<void> setServerHost(String newHost, {int? corePort, int? aiPort, int? voicePort}) async {
    _host = _sanitizeHost(newHost);
    if (corePort != null) _corePort = corePort;
    if (aiPort != null) _aiPort = aiPort;
    if (voicePort != null) _voicePort = voicePort;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsHostKey, _host);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> resetToDefault() async {
    _host = _defaultPlatformHost();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsHostKey);
    } catch (_) {}
    notifyListeners();
  }

  /// Verifica conectividad real contra el Core API (:8000/health) compartido con la web.
  Future<Map<String, dynamic>> checkBackendHealth({String? candidateHost}) async {
    final targetHost = candidateHost != null ? _sanitizeHost(candidateHost) : _host;
    final uri = Uri.parse('http://$targetHost:$_corePort/health');
    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
        return {
          'ok': true,
          'host': targetHost,
          'data': decoded,
        };
      }
      return {
        'ok': false,
        'host': targetHost,
        'error': 'HTTP ${resp.statusCode}',
      };
    } catch (e) {
      return {
        'ok': false,
        'host': targetHost,
        'error': e.toString(),
      };
    }
  }
}
