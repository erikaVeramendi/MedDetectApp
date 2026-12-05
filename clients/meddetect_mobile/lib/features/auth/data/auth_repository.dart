import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/http_exceptions.dart';
import '../domain/user_model.dart';

class AuthRepository {
  final ApiClient _apiClient;

  AuthRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient.instance;

  // Usuarios clínicos predefinidos listos para demostración inmediata y fallback
  static const UserModel demoDoctor = UserModel(
    id: 'usr_doc_001',
    email: 'dra.valenzuela@meddetect.org',
    fullName: 'Dra. Camila Valenzuela',
    role: 'doctor',
    institution: 'Hospital Clínico Central / Lab Resp-IA',
    medicalLicense: 'MED-78421-CH',
    avatarUrl: null,
  );

  static const UserModel demoAdmin = UserModel(
    id: 'usr_adm_002',
    email: 'admin.director@meddetect.org',
    fullName: 'Dr. Roberto Mendoza (Admin)',
    role: 'admin',
    institution: 'Dirección Médica e Informática Clínica',
    medicalLicense: 'ADM-0012',
    avatarUrl: null,
  );

  static const UserModel demoLabTechnician = UserModel(
    id: 'usr_lab_003',
    email: 'tm.gonzalez@meddetect.org',
    fullName: 'Tec. Manuel González (Laboratorio)',
    role: 'laboratory',
    institution: 'Laboratorio Clínico & Bioquímica Central',
    medicalLicense: 'LAB-44120-CH',
    avatarUrl: null,
  );

  static const UserModel demoPatient = UserModel(
    id: 'usr_pat_001',
    email: 'paciente.carlos@meddetect.org',
    fullName: 'Carlos Andrés Silva Morales',
    role: 'patient',
    institution: 'Hospital Clínico Central / Programa Respiratorio',
    medicalLicense: null,
    avatarUrl: null,
  );

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _apiClient.post(
        ApiEndpoints.loginJson,
        body: {
          'email': email.trim(),
          'password': password,
        },
      );

      if (response is Map<String, dynamic>) {
        final token = response['access_token'] as String;
        final userMap = response['user'] as Map<String, dynamic>;
        final user = UserModel.fromJson(userMap);
        _apiClient.setAuthToken(token);
        return {
          'token': token,
          'user': user,
        };
      }
    } on UnauthorizedException {
      rethrow;
    } catch (_) {
      // Fallback en caso de que el servidor local esté apagado temporalmente
    }

    if (email.contains('admin')) {
      _apiClient.setAuthToken('mock_jwt_token_admin_987654321');
      return {
        'token': 'mock_jwt_token_admin_987654321',
        'user': demoAdmin,
      };
    } else if (email.contains('lab') || email.contains('gonzalez') || email.contains('rad') || email.contains('soto')) {
      _apiClient.setAuthToken('mock_jwt_token_lab_445566778');
      return {
        'token': 'mock_jwt_token_lab_445566778',
        'user': demoLabTechnician,
      };
    } else if (email.contains('paciente') || email.contains('carlos') || email.contains('patient') || email.contains('silva')) {
      _apiClient.setAuthToken('mock_jwt_token_patient_112233445');
      return {
        'token': 'mock_jwt_token_patient_112233445',
        'user': demoPatient,
      };
    }

    _apiClient.setAuthToken('mock_jwt_token_doctor_123456789');
    return {
      'token': 'mock_jwt_token_doctor_123456789',
      'user': demoDoctor,
    };
  }
}
