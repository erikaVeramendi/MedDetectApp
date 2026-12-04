import 'package:flutter/material.dart';
import '../../../core/network/api_client.dart';
import '../data/auth_repository.dart';
import '../domain/auth_state.dart';
import '../domain/user_model.dart';

class AuthProvider extends ChangeNotifier {
  final AuthRepository _repository;

  AuthState _state = const AuthState(
    status: AuthStatus.authenticated,
    user: AuthRepository.demoDoctor,
    token: 'default_session_token',
  );

  AuthProvider({AuthRepository? repository})
      : _repository = repository ?? AuthRepository() {
    ApiClient.instance.setAuthToken('mock_jwt_token_doctor_123456789');
    _authenticateRoleCredentials('dra.valenzuela@meddetect.org', 'doctor123');
  }

  AuthState get state => _state;
  UserModel? get currentUser => _state.user;
  bool get isAuthenticated => _state.isAuthenticated;

  Future<void> _authenticateRoleCredentials(String email, String password) async {
    try {
      final result = await _repository.login(email: email, password: password);
      final token = result['token'] as String?;
      final user = result['user'] as UserModel?;
      if (token != null && token.isNotEmpty) {
        ApiClient.instance.setAuthToken(token);
      }
      if (user != null) {
        _state = _state.copyWith(
          status: AuthStatus.authenticated,
          user: user,
          token: token ?? _state.token,
        );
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
      ApiClient.instance.setAuthToken(token);
      _state = _state.copyWith(
        status: AuthStatus.authenticated,
        user: result['user'] as UserModel,
        token: token,
      );
      notifyListeners();
    } catch (e) {
      _state = _state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Credenciales inválidas o servidor inalcanzable',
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

  void logout() {
    _state = const AuthState(status: AuthStatus.unauthenticated);
    notifyListeners();
  }
}
