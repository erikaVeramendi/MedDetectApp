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

  static final List<PatientModel> _samplePatients = [
    PatientModel(
      id: 'pat_001',
      medicalRecordNumber: 'HC-2026-0089',
      nationalId: '14.892.411-K',
      firstName: 'Rosa Elena',
      lastName: 'Fuentes Morales',
      birthDate: DateTime(1960, 4, 15),
      gender: 'Femenino',
      phone: '+56 9 8765 4321',
      email: 'rosa.fuentes@correo.cl',
      address: 'Av. Providencia 1240, Depto 402, Santiago',
      hasSmokingHistory: true,
      hasCopd: true,
      hasHypertension: true,
      occupationalExposure: 'Industria textil (polvo de fibra)',
      allergyNotes: 'Penicilina',
      createdAt: DateTime.now().subtract(const Duration(days: 45)),
      status: 'in_treatment',
      lastConsultationDate: DateTime.now().subtract(const Duration(hours: 2)),
      lastClinicalActivity: 'RX Tórax AP solicitada e inferencia IA en proceso',
      trackingStatus: 'Alerta respiratoria (SatO2 89%)',
    ),
    PatientModel(
      id: 'pat_002',
      medicalRecordNumber: 'HC-2026-0120',
      nationalId: '18.234.901-2',
      firstName: 'Héctor',
      lastName: 'Tapia Godoy',
      birthDate: DateTime(1985, 11, 23),
      gender: 'Masculino',
      phone: '+56 9 7654 3210',
      email: 'hector.tapia@correo.cl',
      address: 'Calle Los Alerces 450, La Florida, Santiago',
      hasAsthma: true,
      hasSmokingHistory: false,
      allergyNotes: 'AINES (Aspirina)',
      createdAt: DateTime.now().subtract(const Duration(days: 20)),
      status: 'active',
      lastConsultationDate: DateTime.now().subtract(const Duration(hours: 5)),
      lastClinicalActivity: 'Consulta de control por tos seca post-infecciosa',
      trackingStatus: 'En seguimiento activo',
    ),
    PatientModel(
      id: 'pat_003',
      medicalRecordNumber: 'HC-2026-0145',
      nationalId: '11.542.109-8',
      firstName: 'Mariana',
      lastName: 'Sepúlveda Castro',
      birthDate: DateTime(1955, 8, 9),
      gender: 'Femenino',
      phone: '+56 9 6543 2109',
      email: 'mariana.sepulveda@correo.cl',
      address: 'Pasaje El Roble 22, Maipú, Santiago',
      hasSmokingHistory: true,
      hasDiabetes: true,
      hasHypertension: true,
      occupationalExposure: 'Transporte de carga pesada',
      createdAt: DateTime.now().subtract(const Duration(days: 5)),
      status: 'in_treatment',
      lastConsultationDate: DateTime.now().subtract(const Duration(days: 1)),
      lastClinicalActivity: 'Angio-TAC y Dímero D solicitados por sospecha TEP',
      trackingStatus: 'Alerta prioritaria (TEP)',
    ),
    PatientModel(
      id: 'pat_004',
      medicalRecordNumber: 'HC-2026-0160',
      nationalId: '16.789.012-3',
      firstName: 'Carlos',
      lastName: 'Morales Vega',
      birthDate: DateTime(1992, 3, 14),
      gender: 'Masculino',
      phone: '+56 9 5432 1098',
      email: 'carlos.morales@correo.cl',
      address: 'Av. Las Condes 9800, Santiago',
      hasAsthma: true,
      hasSmokingHistory: false,
      createdAt: DateTime.now().subtract(const Duration(days: 30)),
      status: 'active',
      lastConsultationDate: DateTime.now().subtract(const Duration(days: 3)),
      lastClinicalActivity: 'Espirometría basal completada post-crisis asmática',
      trackingStatus: 'Estable compensado',
    ),
  ];

  List<PatientModel> get cachedPatients => List.unmodifiable(_samplePatients);

  List<PatientModel> filterLocal({String? query}) {
    if (query == null || query.trim().isEmpty) {
      return List.unmodifiable(_samplePatients);
    }
    final q = query.toLowerCase().trim();
    return _samplePatients.where((p) {
      return p.fullName.toLowerCase().contains(q) ||
          p.nationalId.toLowerCase().contains(q) ||
          p.medicalRecordNumber.toLowerCase().contains(q) ||
          p.trackingStatus.toLowerCase().contains(q);
    }).toList();
  }

  Future<List<PatientModel>> getPatients({String? query}) async {
    try {
      final url = (query != null && query.trim().isNotEmpty)
          ? '${ApiEndpoints.patients}?query=${Uri.encodeComponent(query.trim())}'
          : ApiEndpoints.patients;
      final response = await _apiClient.get(url);
      if (response is List) {
        final remoteList = response
            .map((item) => PatientModel.fromJson(item as Map<String, dynamic>))
            .toList();
        if (query == null || query.trim().isEmpty) {
          _samplePatients
            ..clear()
            ..addAll(remoteList);
          notifyListeners();
        }
        return remoteList;
      }
    } catch (_) {
      // Fallback a caché en memoria si el backend local aún no responde
    }

    return filterLocal(query: query);
  }

  Future<PatientModel?> getPatientById(String id) async {
    try {
      final response = await _apiClient.get(ApiEndpoints.patientDetail(id));
      if (response is Map<String, dynamic>) {
        return PatientModel.fromJson(response);
      }
    } catch (_) {
      // Fallback a caché local
    }
    return _samplePatients.firstWhere(
      (p) => p.id == id,
      orElse: () => _samplePatients.first,
    );
  }

  Future<PatientModel> addPatient(PatientModel newPatient) async {
    _samplePatients.insert(0, newPatient);
    notifyListeners();
    try {
      final response = await _apiClient.post(
        ApiEndpoints.patients,
        body: newPatient.toJson(),
      );
      if (response is Map<String, dynamic>) {
        final saved = PatientModel.fromJson(response);
        final idx = _samplePatients.indexWhere((p) => p.id == newPatient.id);
        if (idx >= 0) {
          _samplePatients[idx] = saved;
        }
        notifyListeners();
        return saved;
      }
    } catch (_) {
      // Mantiene el paciente en memoria si el backend está offline
    }
    return newPatient;
  }

  Future<PatientModel> updatePatient(PatientModel updated) async {
    final idx = _samplePatients.indexWhere((p) => p.id == updated.id);
    if (idx >= 0) {
      _samplePatients[idx] = updated;
      notifyListeners();
    }
    try {
      final response = await _apiClient.put(
        ApiEndpoints.patientDetail(updated.id),
        body: updated.toJson(),
      );
      if (response is Map<String, dynamic>) {
        final saved = PatientModel.fromJson(response);
        if (idx >= 0) {
          _samplePatients[idx] = saved;
          notifyListeners();
        }
        return saved;
      }
    } catch (_) {
      // Mantiene cambios en memoria si el backend está offline
    }
    return updated;
  }

  Future<void> deletePatient(String id) async {
    _samplePatients.removeWhere((p) => p.id == id);
    notifyListeners();
    try {
      await _apiClient.delete(ApiEndpoints.patientDetail(id));
    } catch (_) {
      // Eliminado de memoria local
    }
  }

  static void updatePatientActivity(
    String patientId, {
    required String lastActivity,
    String? trackingStatus,
  }) {
    final idx = _samplePatients.indexWhere((p) => p.id == patientId);
    if (idx >= 0) {
      final p = _samplePatients[idx];
      _samplePatients[idx] = PatientModel(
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

    // Sincronizar con PostgreSQL en segundo plano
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
