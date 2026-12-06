import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../domain/consultation_model.dart';

class ConsultationRepository {
  final ApiClient _apiClient;

  ConsultationRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient.instance;

  static final List<ConsultationModel> _consultations = [];

  List<ConsultationModel> get cachedConsultations => List.unmodifiable(_consultations);

  Future<List<ConsultationModel>> getConsultations({
    ConsultationStatus? statusFilter,
    String? searchQuery,
  }) async {
    if (_apiClient.jwtToken == null || _apiClient.jwtToken!.isEmpty) {
      return const [];
    }
    final response = await _apiClient.get(ApiEndpoints.consultations);
    if (response is List) {
      final remoteList = response
          .whereType<Map<String, dynamic>>()
          .map(ConsultationModel.fromJson)
          .toList();
      _consultations
        ..clear()
        ..addAll(remoteList);
    }

    var list = List<ConsultationModel>.from(_consultations);

    if (statusFilter != null) {
      list = list.where((c) => c.status == statusFilter).toList();
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.toLowerCase();
      list = list
          .where((c) =>
              c.patientName.toLowerCase().contains(q) ||
              c.chiefComplaint.toLowerCase().contains(q) ||
              c.clinicalImpression.toLowerCase().contains(q))
          .toList();
    }

    return list;
  }

  Future<ConsultationModel?> getConsultationById(String id) async {
    if (_apiClient.jwtToken == null || _apiClient.jwtToken!.isEmpty) {
      return null;
    }
    final response = await _apiClient.get(ApiEndpoints.consultationDetail(id));
    if (response is Map<String, dynamic>) {
      return ConsultationModel.fromJson(response);
    }
    return null;
  }

  Future<void> saveConsultation(ConsultationModel model) async {
    final res = await _apiClient.post(
      ApiEndpoints.consultations,
      body: model.toJson(),
    );
    final saved = (res is Map<String, dynamic>) ? ConsultationModel.fromJson(res) : model;
    final idx = _consultations.indexWhere((c) => c.id == saved.id);
    if (idx >= 0) {
      _consultations[idx] = saved;
    } else {
      _consultations.insert(0, saved);
    }
  }
}
