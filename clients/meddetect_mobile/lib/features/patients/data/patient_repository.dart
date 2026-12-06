import 'package:flutter/foundation.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../domain/patient_model.dart';

class PatientRepository extends ChangeNotifier {
  static final PatientRepository instance = PatientRepository._internal();

  final ApiClient _apiClient;

  PatientRepository._internal({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient.instance;

  factory PatientRepository({ApiClient? apiClient}) {
    return instance;
  }

  static final List<PatientModel> _patients = [];

  List<PatientModel> get cachedPatients => List.unmodifiable(_patients);

  void clear() {
    _patients.clear();
    notifyListeners();
  }

  List<PatientModel> filterLocal({String? query}) {
    if (query == null || query.trim().isEmpty) {
      return List.unmodifiable(_patients);
    }
    final q = query.toLowerCase().trim();
    return _patients.where((p) {
      return p.fullName.toLowerCase().contains(q) ||
          p.nationalId.toLowerCase().contains(q) ||
          p.medicalRecordNumber.toLowerCase().contains(q) ||
          p.trackingStatus.toLowerCase().contains(q);
    }).toList();
  }

  Future<List<PatientModel>> getPatients({String? query}) async {
    if (_apiClient.jwtToken == null || _apiClient.jwtToken!.isEmpty) {
      return const [];
    }
    final url = (query != null && query.trim().isNotEmpty)
        ? '${ApiEndpoints.patients}?query=${Uri.encodeComponent(query.trim())}'
        : ApiEndpoints.patients;
    final response = await _apiClient.get(url);
    if (response is List) {
      final remoteList = response
          .whereType<Map<String, dynamic>>()
          .map(PatientModel.fromJson)
          .toList();
      if (query == null || query.trim().isEmpty) {
        _patients
          ..clear()
          ..addAll(remoteList);
        notifyListeners();
      }
      return remoteList;
    }
    return const [];
  }

  Future<PatientModel?> getPatientById(String id) async {
    if (_apiClient.jwtToken == null || _apiClient.jwtToken!.isEmpty) {
      return null;
    }
    final response = await _apiClient.get(ApiEndpoints.patientDetail(id));
    if (response is Map<String, dynamic>) {
      return PatientModel.fromJson(response);
    }
    return null;
  }

  Future<PatientModel> addPatient(PatientModel newPatient) async {
    final response = await _apiClient.post(
      ApiEndpoints.patients,
      body: newPatient.toJson(),
    );
    if (response is Map<String, dynamic>) {
      final saved = PatientModel.fromJson(response);
      _patients.removeWhere((p) => p.id == saved.id);
      _patients.insert(0, saved);
      notifyListeners();
      return saved;
    }
    throw Exception('El servidor no devolvió el paciente registrado.');
  }

  Future<PatientModel> updatePatient(PatientModel updated) async {
    final response = await _apiClient.put(
      ApiEndpoints.patientDetail(updated.id),
      body: updated.toJson(),
    );
    if (response is Map<String, dynamic>) {
      final saved = PatientModel.fromJson(response);
      final idx = _patients.indexWhere((p) => p.id == saved.id);
      if (idx >= 0) {
        _patients[idx] = saved;
      } else {
        _patients.insert(0, saved);
      }
      notifyListeners();
      return saved;
    }
    throw Exception('El servidor no devolvió el paciente actualizado.');
  }

  Future<void> deletePatient(String id) async {
    await _apiClient.delete(ApiEndpoints.patientDetail(id));
    _patients.removeWhere((p) => p.id == id);
    notifyListeners();
  }

  static void updatePatientActivity(
    String patientId, {
    required String lastActivity,
    String? trackingStatus,
  }) {
    final idx = _patients.indexWhere((p) => p.id == patientId);
    if (idx >= 0) {
      final p = _patients[idx];
      _patients[idx] = PatientModel(
        id: p.id,
        medicalRecordNumber: p.medicalRecordNumber,
        nationalId: p.nationalId,
        firstName: p.firstName,
        lastName: p.lastName,
        birthDate: p.birthDate,
        gender: p.gender,
        phone: p.phone,
        email: p.email,
        address: p.address,
        hasAsthma: p.hasAsthma,
        hasSmokingHistory: p.hasSmokingHistory,
        hasCopd: p.hasCopd,
        hasDiabetes: p.hasDiabetes,
        hasHypertension: p.hasHypertension,
        occupationalExposure: p.occupationalExposure,
        allergyNotes: p.allergyNotes,
        createdAt: p.createdAt,
        status: p.status,
        lastConsultationDate: DateTime.now(),
        lastClinicalActivity: lastActivity,
        trackingStatus: trackingStatus ?? p.trackingStatus,
      );
      instance.notifyListeners();
    }

    if (ApiClient.instance.jwtToken != null && ApiClient.instance.jwtToken!.isNotEmpty) {
      ApiClient.instance
          .put(
            ApiEndpoints.patientDetail(patientId),
            body: {
              'last_consultation_date': DateTime.now().toIso8601String(),
              'last_clinical_activity': lastActivity,
              if (trackingStatus != null) 'tracking_status': trackingStatus,
            },
          )
          .catchError((_) => null);
    }
  }
}
