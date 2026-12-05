import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../domain/consultation_model.dart';

class ConsultationRepository {
  final ApiClient _apiClient;

  ConsultationRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient.instance;

  static final List<ConsultationModel> _consultations = [
    ConsultationModel(
      id: 'cst_101',
      patientId: 'pat_001',
      patientName: 'Rosa Elena Fuentes',
      doctorId: 'usr_doc_001',
      doctorName: 'Dra. Camila Valenzuela',
      dateTime: DateTime.now().subtract(const Duration(hours: 2)),
      status: ConsultationStatus.inProgress,
      chiefComplaint: 'Tos productiva con desgarro mucopurulento y disnea progresiva de 5 días',
      symptoms: const [
        RespiratorySymptom(code: 'SYMP_01', name: 'Tos Productiva', severity: 'severe', daysOfEvolution: 5),
        RespiratorySymptom(code: 'SYMP_02', name: 'Disnea de medianos esfuerzos', severity: 'moderate', daysOfEvolution: 3),
        RespiratorySymptom(code: 'SYMP_03', name: 'Sensación Febril', severity: 'moderate', daysOfEvolution: 2),
      ],
      clinicalHistoryNotes: 'Antecedente de EPOC y tabaquismo (IPA 15). Sin alergias medicamentosas conocidas.',
      temperature: 38.2,
      oxygenSaturation: 89,
      heartRate: 98,
      respiratoryRate: 24,
      physicalExamination: 'Murmullo pulmonar disminuido globalmente con crepitaciones húmedas en base pulmonar derecha. Sin signos de tiraje intercostal.',
      requiresXRay: true,
      studyId: 'std_rx_001',
      clinicalImpression: 'Sospecha de Neumonía Adquirida en la Comunidad (NAC) basal derecha en paciente con EPOC descompensada. Insuficiencia respiratoria parcial.',
      plan: '1. Cánula nasal de oxígeno a 2 L/min para titular SatO2 > 92%.\n2. RX Tórax urgente y analítica sanguínea.\n3. Amoxicilina + Ácido Clavulánico 875/125 mg c/12h VO.\n4. Salbutamol 2 puff c/6h en aerosol.',
      isConfirmedByDoctor: false,
    ),
    ConsultationModel(
      id: 'cst_102',
      patientId: 'pat_002',
      patientName: 'Héctor Tapia Godoy',
      doctorId: 'usr_doc_001',
      doctorName: 'Dra. Camila Valenzuela',
      dateTime: DateTime.now().subtract(const Duration(hours: 5)),
      status: ConsultationStatus.draft,
      chiefComplaint: 'Control post-alta por bronquitis aguda y tos seca persistente',
      symptoms: const [
        RespiratorySymptom(code: 'SYMP_04', name: 'Tos seca irritativa', severity: 'mild', daysOfEvolution: 12),
      ],
      clinicalHistoryNotes: 'Hipertensión arterial en tratamiento con Enalapril. No fumador.',
      temperature: 36.6,
      oxygenSaturation: 96,
      heartRate: 72,
      respiratoryRate: 16,
      physicalExamination: 'Campos pulmonares bien ventilados, sin ruidos agregados ni sibilancias.',
      requiresXRay: false,
      clinicalImpression: 'Tos post-infecciosa subaguda en resolución. Auscultación normal.',
      plan: '1. Hidratación abundante.\n2. Suspensión de antibióticos.\n3. Control SOS si reaparece fiebre.',
      isConfirmedByDoctor: false,
    ),
    ConsultationModel(
      id: 'cst_103',
      patientId: 'pat_003',
      patientName: 'Mariana Sepúlveda Castro',
      doctorId: 'usr_doc_001',
      doctorName: 'Dra. Camila Valenzuela',
      dateTime: DateTime.now().subtract(const Duration(days: 1)),
      status: ConsultationStatus.pendingReview,
      chiefComplaint: 'Disnea súbita y dolor pleurítico en hemitórax izquierdo',
      symptoms: const [
        RespiratorySymptom(code: 'SYMP_05', name: 'Dolor pleurítico', severity: 'severe', daysOfEvolution: 1),
        RespiratorySymptom(code: 'SYMP_02', name: 'Disnea de reposo', severity: 'severe', daysOfEvolution: 1),
      ],
      clinicalHistoryNotes: 'Uso de anticonceptivos orales combinados. Viaje prolongado en avión hace 3 días.',
      temperature: 37.1,
      oxygenSaturation: 91,
      heartRate: 110,
      respiratoryRate: 26,
      physicalExamination: 'Taquicárdica, taquipneica. Hipofonesis en base izquierda. Score de Wells moderado-alto.',
      requiresXRay: true,
      studyId: 'std_rx_003',
      clinicalImpression: 'Alta sospecha de Tromboembolismo Pulmonar (TEP). Requiere confirmación con Angio-TAC y Dímero D.',
      plan: '1. Traslado inmediato a Unidad de Cuidados Intermedios.\n2. Angio-TAC pulmonar de urgencia.\n3. Inicio de heparina de bajo peso molecular si no hay contraindicaciones.',
      isConfirmedByDoctor: false,
    ),
    ConsultationModel(
      id: 'cst_104',
      patientId: 'pat_004',
      patientName: 'Carlos Morales Vega',
      doctorId: 'usr_doc_001',
      doctorName: 'Dra. Camila Valenzuela',
      dateTime: DateTime.now().subtract(const Duration(days: 3)),
      status: ConsultationStatus.finalized,
      chiefComplaint: 'Asma bronquial con exacerbación leve tras exposición a alérgenos ambientales',
      symptoms: const [
        RespiratorySymptom(code: 'SYMP_06', name: 'Sibilancias espiratorias', severity: 'moderate', daysOfEvolution: 2),
      ],
      clinicalHistoryNotes: 'Asma alérgica desde la infancia. Tratamiento de mantención con Budesonida/Formoterol.',
      temperature: 36.8,
      oxygenSaturation: 97,
      heartRate: 78,
      respiratoryRate: 18,
      physicalExamination: 'Sibilancias espiratorias bilaterales dispersas. Flujo espiratorio máximo (PEF) 75% del teórico.',
      requiresXRay: false,
      clinicalImpression: 'Crisis asmática leve compensada post aerosolterapia.',
      plan: '1. Mantener Budesonida/Formoterol 160/4.5 mcg 2 inhalaciones c/12h.\n2. Salbutamol de rescate según necesidad.\n3. Control con espirometría en 3 semanas.',
      isConfirmedByDoctor: true,
      finalizedAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
  ];

  List<ConsultationModel> get cachedConsultations => List.unmodifiable(_consultations);

  Future<List<ConsultationModel>> getConsultations({
    ConsultationStatus? statusFilter,
    String? searchQuery,
  }) async {
    try {
      final response = await _apiClient.get(ApiEndpoints.consultations);
      if (response is List) {
        final remoteList = response
            .map((e) => ConsultationModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _consultations
          ..clear()
          ..addAll(remoteList);
      }
    } catch (_) {
      // Fallback a caché en memoria si el backend local está offline
    }

    var list = _consultations;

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
    try {
      final response = await _apiClient.get(ApiEndpoints.consultationDetail(id));
      if (response is Map<String, dynamic>) {
        return ConsultationModel.fromJson(response);
      }
    } catch (_) {}

    try {
      return _consultations.firstWhere((c) => c.id == id);
    } catch (_) {
      return _consultations.first;
    }
  }

  void saveConsultation(ConsultationModel model) {
    final idx = _consultations.indexWhere((c) => c.id == model.id);
    if (idx >= 0) {
      _consultations[idx] = model;
    } else {
      _consultations.insert(0, model);
    }

    // Persistir en PostgreSQL vía Core API
    _apiClient
        .post(
          ApiEndpoints.consultations,
          body: model.toJson(),
        )
        .catchError((_) => null);
  }
}
