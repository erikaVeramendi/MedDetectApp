import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/http_exceptions.dart';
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
      if (savedToken == null || savedToken.isEmpty) return;

      // Validar token estrictamente contra PostgreSQL/FastAPI (/api/v1/auth/me)
      ApiClient.instance.setAuthToken(savedToken);
      final freshUser = await _repository.getMe();
      await _persistSession(savedToken, freshUser);
      _state = AuthState(
        status: AuthStatus.authenticated,
        user: freshUser,
        token: savedToken,
      );
      LocalNotificationService.instance.startRealtimeSync();
      notifyListeners();
    } catch (_) {
      // Si el backend está apagado o el JWT expiró, limpiar sesión y exigir login real
      await logout();
    }
  }

  Future<void> _persistSession(String token, UserModel user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsTokenKey, token);
      await prefs.setString(_prefsUserKey, jsonEncode(user.toJson()));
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
    } on UnauthorizedException {
      ApiClient.instance.setAuthToken(null);
      _state = _state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Correo o contraseña incorrectos.',
      );
      notifyListeners();
    } on NetworkException {
      ApiClient.instance.setAuthToken(null);
      _state = _state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'No se pudo conectar al servidor MedDetect. Verifica que el backend esté activo y la IP en Configuración.',
      );
      notifyListeners();
    } catch (e) {
      ApiClient.instance.setAuthToken(null);
      _state = _state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'No se pudo iniciar sesión contra el servidor MedDetect.',
      );
      notifyListeners();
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
