import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/http_exceptions.dart';
import '../domain/user_model.dart';

class AuthRepository {
  final ApiClient _apiClient;

  AuthRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient.instance;

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post(
      ApiEndpoints.loginJson,
      body: {
        'email': email.trim(),
        'password': password,
      },
    );

    if (response is Map<String, dynamic> &&
        response['access_token'] is String &&
        response['user'] is Map<String, dynamic>) {
      final token = response['access_token'] as String;
      final user = UserModel.fromJson(response['user'] as Map<String, dynamic>);
      _apiClient.setAuthToken(token);
      return {
        'token': token,
        'user': user,
      };
    }

    throw ServerException('Respuesta inesperada del servidor de autenticación.');
  }

  Future<UserModel> getMe() async {
    final response = await _apiClient.get(ApiEndpoints.me);
    if (response is Map<String, dynamic>) {
      return UserModel.fromJson(response);
    }
    throw UnauthorizedException('No se pudo validar la sesión activa.');
  }
}
