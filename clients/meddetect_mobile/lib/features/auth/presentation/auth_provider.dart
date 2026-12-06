import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/local_notification_service.dart';
import '../data/auth_repository.dart';
import '../domain/auth_state.dart';
import '../domain/user_model.dart';

class AuthProvider extends ChangeNotifier {
  static const String _prefsTokenKey = 'meddetect_auth_jwt';
  static const String _prefsUserKey = 'meddetect_auth_user';

  final AuthRepository _repository;

  AuthState _state = const AuthState(
    status: AuthStatus.unauthenticated,
  );

  AuthProvider({AuthRepository? repository})
      : _repository = repository ?? AuthRepository() {
    _restoreSavedSession();
  }

  AuthState get state => _state;
  UserModel? get currentUser => _state.user;
  bool get isAuthenticated => _state.isAuthenticated;

  Future<void> _restoreSavedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_prefsTokenKey);
      final savedUserJson = prefs.getString(_prefsUserKey);
      if (savedToken != null &&
          savedToken.isNotEmpty &&
          savedUserJson != null &&
          savedUserJson.isNotEmpty) {
        final decoded = jsonDecode(savedUserJson) as Map<String, dynamic>;
        final user = UserModel.fromJson(decoded);
        ApiClient.instance.setAuthToken(savedToken);
        _state = AuthState(
          status: AuthStatus.authenticated,
          user: user,
          token: savedToken,
        );
        LocalNotificationService.instance.startRealtimeSync();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _persistSession(String token, UserModel user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsTokenKey, token);
      await prefs.setString(_prefsUserKey, jsonEncode(user.toJson()));
    } catch (_) {}
  }

  Future<void> _authenticateRoleCredentials(String email, String password) async {
    try {
      final result = await _repository.login(email: email, password: password);
      final token = result['token'] as String?;
      final user = result['user'] as UserModel?;
      if (token != null && token.isNotEmpty) {
        ApiClient.instance.setAuthToken(token);
      }
      if (user != null) {
        final activeToken = token ?? _state.token ?? '';
        _state = _state.copyWith(
          status: AuthStatus.authenticated,
          user: user,
          token: activeToken,
        );
        if (activeToken.isNotEmpty) {
          await _persistSession(activeToken, user);
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> login(String email, String password) async {
    _state = _state.copyWith(status: AuthStatus.loading, errorMessage: null);
    notifyListeners();

    try {
      final result = await _repository.login(email: email, password: password);
      final token = result['token'] as String;
      final user = result['user'] as UserModel;
      ApiClient.instance.setAuthToken(token);
      await _persistSession(token, user);
      _state = _state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        token: token,
      );
      LocalNotificationService.instance.startRealtimeSync();
      notifyListeners();
    } catch (e) {
      _state = _state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Credenciales inválidas o servidor MedDetect inalcanzable. Verifique la IP en Configurar Servidor.',
      );
      notifyListeners();
    }
  }

  void switchRole(String role) {
    if (role == 'admin') {
      _state = _state.copyWith(
        user: AuthRepository.demoAdmin,
        status: AuthStatus.authenticated,
      );
      notifyListeners();
      _authenticateRoleCredentials('admin.director@meddetect.org', 'admin123');
    } else if (role == 'laboratory' || role == 'lab' || role == 'radiologist' || role == 'rad') {
      _state = _state.copyWith(
        user: AuthRepository.demoLabTechnician,
        status: AuthStatus.authenticated,
      );
      notifyListeners();
      _authenticateRoleCredentials('tm.gonzalez@meddetect.org', 'lab123');
    } else if (role == 'patient' || role == 'paciente') {
      _state = _state.copyWith(
        user: AuthRepository.demoPatient,
        status: AuthStatus.authenticated,
      );
      notifyListeners();
      _authenticateRoleCredentials('paciente.carlos@meddetect.org', 'paciente123');
    } else {
      _state = _state.copyWith(
        user: AuthRepository.demoDoctor,
        status: AuthStatus.authenticated,
      );
      notifyListeners();
      _authenticateRoleCredentials('dra.valenzuela@meddetect.org', 'doctor123');
    }
  }

  Future<void> logout() async {
    LocalNotificationService.instance.stopRealtimeSync();
    ApiClient.instance.setAuthToken(null);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsTokenKey);
      await prefs.remove(_prefsUserKey);
    } catch (_) {}
    _state = const AuthState(status: AuthStatus.unauthenticated);
    notifyListeners();
  }
}
