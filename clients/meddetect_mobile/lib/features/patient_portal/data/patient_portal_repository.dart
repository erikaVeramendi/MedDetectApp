import 'package:flutter/material.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../consultation/data/consultation_repository.dart';
import '../../consultation/domain/consultation_model.dart';
import '../../patients/data/patient_repository.dart';
import '../domain/patient_portal_models.dart';

class PatientPortalRepository extends ChangeNotifier {
  final ApiClient _apiClient = ApiClient.instance;
  String _patientId = 'pat_004';
  String get activePatientId => _patientId;

  void setActivePatientId(String patientId) {
    final clean = patientId.trim();
    if (clean.isEmpty || clean == _patientId) return;
    _patientId = clean;
    syncFromBackend();
  }

  PatientPortalRepository() {
    syncFromBackend();
  }

  Future<void> syncFromBackend() async {
    try {
      final res = await _apiClient.get(ApiEndpoints.patientPortalSummary(_patientId));
      if (res is Map<String, dynamic>) {
        final prof = res['profile'] ?? res['patient'];
        if (prof is Map<String, dynamic>) {
          final fullName = prof['full_name']?.toString() ??
              '${prof['first_name'] ?? ''} ${prof['last_name'] ?? ''}'.trim();
          _profile = _profile.copyWith(
            fullName: fullName.isNotEmpty ? fullName : _profile.fullName,
            nationalId: prof['national_id']?.toString() ?? _profile.nationalId,
            medicalRecordNumber: prof['medical_record_number']?.toString() ?? _profile.medicalRecordNumber,
            gender: prof['gender']?.toString() ?? _profile.gender,
            phone: prof['phone']?.toString() ?? _profile.phone,
            email: prof['email']?.toString() ?? _profile.email,
            address: prof['address']?.toString() ?? _profile.address,
          );
        }

        final studiesRaw = res['image_studies'] ?? res['studies'];
        if (studiesRaw is List && studiesRaw.isNotEmpty) {
          final parsedStudies = <PatientStudyItem>[];
          for (final item in studiesRaw) {
            if (item is Map<String, dynamic>) {
              final rawImg = (item['image_url'] ?? item['file_path'])?.toString();
              final rawGrad = (item['gradcam_url'] ?? item['gradcam_heatmap_path'])?.toString();
              final valStatus = item['doctor_validation_status']?.toString() ?? 'validated';
              parsedStudies.add(
                PatientStudyItem(
                  id: item['id']?.toString() ?? 'std_db',
                  code: item['code']?.toString() ?? 'EST-2026',
                  title: item['title']?.toString() ??
                      'Radiografía de Tórax (${item['projection'] ?? 'PA'})',
                  requestedDate: item['requested_date'] != null
                      ? DateTime.tryParse(item['requested_date'].toString()) ?? DateTime.now()
                      : (DateTime.tryParse(item['created_at']?.toString() ?? '') ?? DateTime.now()),
                  performedDate: item['performed_date'] != null
                      ? DateTime.tryParse(item['performed_date'].toString())
                      : (DateTime.tryParse(item['created_at']?.toString() ?? '') ?? DateTime.now()),
                  modality: item['modality']?.toString() ?? 'Rayos X (RX)',
                  department: item['department']?.toString() ?? 'Imagenología Central',
                  status: valStatus == 'pending' ? StudyStatus.enRevision : StudyStatus.informeDisponible,
                  isImageAuthorized: item['is_image_authorized'] as bool? ?? true,
                  imageUrl: (rawImg != null && rawImg.isNotEmpty) ? rawImg : null,
                  gradCamUrl: (rawGrad != null && rawGrad.isNotEmpty) ? rawGrad : null,
                  hasGradCam: item['has_gradcam'] as bool? ?? (rawGrad != null && rawGrad.isNotEmpty),
                  medicalReport: (item['medical_report'] ?? item['doctor_convalidation_notes'])?.toString(),
                  labFindings: const [],
                  aiAnalysisAuthorized: item['ai_analysis_authorized'] as bool? ?? true,
                  aiFindings: (item['ai_findings'] ?? item['primary_suspected_pathology'])?.toString(),
                  aiSimpleLanguageExplanation: item['ai_simple_explanation']?.toString(),
                  publishedDate: item['published_date'] != null
                      ? DateTime.tryParse(item['published_date'].toString())
                      : DateTime.now(),
                  publishedBy: item['published_by']?.toString() ?? 'Dra. Camila Valenzuela',
                  canDownloadPdf: true,
                ),
              );
            }
          }
          if (parsedStudies.isNotEmpty) {
            _studies
              ..clear()
              ..addAll(parsedStudies);
          }
        }

        final logsRaw = res['symptom_logs'];
        if (logsRaw is List && logsRaw.isNotEmpty) {
          final parsedLogs = <PatientSymptomLogItem>[];
          for (final item in logsRaw) {
            if (item is Map<String, dynamic>) {
              final rawSyms = (item['symptoms'] as List? ?? []).map((e) => e.toString()).toList();
              final cough = item['cough_level']?.toString();
              final fallbackSyms = <String>[
                if (cough != null && cough.isNotEmpty) 'Tos $cough',
                if (item['fever_present'] == true) 'Fiebre',
              ];
              final syms = rawSyms.isNotEmpty
                  ? rawSyms
                  : (fallbackSyms.isNotEmpty ? fallbackSyms : ['Control respiratorio']);
              parsedLogs.add(
                PatientSymptomLogItem(
                  id: item['id']?.toString() ?? 'sym_db',
                  timestamp: DateTime.tryParse((item['logged_at'] ?? item['created_at'])?.toString() ?? '') ??
                      DateTime.now(),
                  symptoms: syms,
                  mmrcGrade: ((item['dyspnea_mmrc'] ?? item['mmrc_grade']) as num?)?.toInt() ?? 1,
                  intensityScore: (item['intensity_score'] as num?)?.toInt() ?? 3,
                  perceivedEvolution: item['perceived_evolution']?.toString() ?? 'Estable',
                  observations: (item['notes'] ?? item['observations'])?.toString() ?? '',
                  isDraft: false,
                  reviewedByDoctor: item['reviewed_by_doctor'] as bool? ?? false,
                  doctorFeedback: item['doctor_feedback']?.toString(),
                ),
              );
            }
          }
          if (parsedLogs.isNotEmpty) {
            _symptomLogs
              ..clear()
              ..addAll(parsedLogs);
          }
        }

        final docsRaw = res['documents'];
        if (docsRaw is List && docsRaw.isNotEmpty) {
          final parsedDocs = <PatientDocumentItem>[];
          for (final item in docsRaw) {
            if (item is Map<String, dynamic>) {
              parsedDocs.add(
                PatientDocumentItem(
                  id: item['id']?.toString() ?? 'doc_db',
                  title: item['title']?.toString() ?? 'Documento Clínico',
                  category: item['category']?.toString() ?? 'published',
                  fileType: (item['file_format'] ?? item['file_type'])?.toString() ?? 'PDF',
                  date: DateTime.tryParse((item['uploaded_at'] ?? item['created_at'])?.toString() ?? '') ??
                      DateTime.now(),
                  sizeBytes: (item['size_bytes'] as num?)?.toInt() ?? 420000,
                  statusDescription: item['status_description']?.toString() ?? 'Disponible en el portal',
                  provenance: (item['uploaded_by'] ?? item['provenance'])?.toString() ?? 'Hospital Clínico Central',
                  downloadAllowed: item['download_allowed'] as bool? ?? true,
                  previewExcerpt: item['preview_excerpt']?.toString() ?? '',
                ),
              );
            }
          }
          if (parsedDocs.isNotEmpty) {
            _documents
              ..clear()
              ..addAll(parsedDocs);
          }
        }

        final notifsRaw = res['notifications'];
        if (notifsRaw is List && notifsRaw.isNotEmpty) {
          final parsedNotifs = <PatientNotificationItem>[];
          for (final item in notifsRaw) {
            if (item is Map<String, dynamic>) {
              parsedNotifs.add(
                PatientNotificationItem(
                  id: item['id']?.toString() ?? 'ntf_db',
                  title: item['title']?.toString() ?? 'Notificación',
                  message: item['message']?.toString() ?? '',
                  category: item['category']?.toString() ?? 'general',
                  timestamp: DateTime.tryParse(item['created_at']?.toString() ?? '') ?? DateTime.now(),
                  isRead: item['is_read'] as bool? ?? false,
                  targetRoute: item['target_route']?.toString() ?? '/patient/home',
                ),
              );
            }
          }
          if (parsedNotifs.isNotEmpty) {
            _notifications
              ..clear()
              ..addAll(parsedNotifs);
          }
        }

        notifyListeners();
      }
    } catch (_) {}
  }
  PatientProfileData _profile = PatientProfileData(
    id: 'usr_pat_001',
    fullName: 'Carlos Andrés Silva Morales',
    nationalId: '16.789.012-3',
    medicalRecordNumber: 'HC-2026-0160',
    birthDate: DateTime(1992, 3, 14),
    gender: 'Masculino',
    phone: '+56 9 5432 1098',
    email: 'carlos.morales@correo.cl',
    address: 'Av. Las Condes 9800, Depto 504, Santiago',
    emergencyContactName: 'Beatriz Morales (Hermana)',
    emergencyContactPhone: '+56 9 9123 4567',
    bloodType: 'A Rh (+)',
    fontSizeScale: 1.0,
    highContrast: false,
    reducedMotion: false,
    voiceSpeed: 1.0,
    notifyByEmail: true,
    notifyByPush: true,
    notifyBySms: false,
  );

  final List<PatientHealthItem> _healthItems = [
    PatientHealthItem(
      id: 'hlth_001',
      category: 'Condición Respiratoria',
      title: 'Asma Mixta de Grado Moderado',
      value: 'En tratamiento activo y seguimiento longitudinal',
      details: 'Patrón obstructivo reversible con respuesta broncodilatadora del 14% post-salbutamol.',
      provenance: DataProvenance.registeredByDoctor,
      date: DateTime(2026, 10, 15),
      authorName: 'Dra. Camila Valenzuela (Neumóloga)',
    ),
    PatientHealthItem(
      id: 'hlth_002',
      category: 'Alergias Verificadas',
      title: 'AINES (Aspirina / Ibuprofeno)',
      value: 'Reacción broncoespástica severa documentada',
      details: 'Contraindicado uso de inhibidores de COX-1. Alternativa autorizada: Paracetamol a dosis bajas.',
      provenance: DataProvenance.registeredByDoctor,
      date: DateTime(2026, 8, 20),
      authorName: 'Dr. Alejandro Soto (Inmunólogo)',
    ),
    PatientHealthItem(
      id: 'hlth_003',
      category: 'Alergias Declaradas',
      title: 'Ácaros del polvo y polen primaveral',
      value: 'Rinitis y prurito ocular estacional',
      details: 'Reportado por el paciente al ingreso del programa.',
      provenance: DataProvenance.declaredByPatient,
      date: DateTime(2026, 9, 1),
      authorName: 'Carlos Andrés Silva (Paciente)',
    ),
    PatientHealthItem(
      id: 'hlth_004',
      category: 'Capacidad Pulmonar',
      title: 'Espirometría: FEV1 78% teórico',
      value: '3.12 L (Valor referencia: 4.00 L)',
      details: 'FVC: 4.10 L (85%). Relación FEV1/FVC: 76.1%. Respuesta significativa al broncodilatador.',
      provenance: DataProvenance.validatedByLab,
      date: DateTime(2026, 10, 12),
      authorName: 'Tec. Manuel González (Lab Función Pulmonar)',
    ),
    PatientHealthItem(
      id: 'hlth_005',
      category: 'Fármacos e Indicaciones',
      title: 'Budesonida / Formoterol (160/4.5 mcg)',
      value: '1 inhalación cada 12 horas + rescate',
      details: 'Terapia de mantenimiento y alivio MART. Enjuague bucal posterior para evitar candidiasis.',
      provenance: DataProvenance.registeredByDoctor,
      date: DateTime(2026, 10, 18),
      authorName: 'Dra. Camila Valenzuela (Neumóloga)',
    ),
    PatientHealthItem(
      id: 'hlth_006',
      category: 'Vacunación Respiratoria',
      title: 'Influenza y Antineumocócica Conjugada',
      value: 'Dosis temporada 2026 al día',
      details: 'Registro verificado en Registro Nacional de Inmunizaciones.',
      provenance: DataProvenance.validatedByLab,
      date: DateTime(2026, 4, 10),
      authorName: 'Vacunatorio Hospital Clínico Central',
    ),
  ];

  final List<PatientConsultationItem> _consultations = [
    PatientConsultationItem(
      id: 'cns_2026_104',
      date: DateTime(2026, 10, 18, 11, 30),
      doctorName: 'Dra. Camila Valenzuela',
      specialty: 'Neumología y Enfermedades Respiratorias',
      institution: 'Hospital Clínico Central • Policlínico de Tórax',
      summary: 'Control evolutivo de asma moderada. Paciente refiere mejoría en la tolerancia al ejercicio tras ajuste de corticosteroide inhalado, sin episodios nocturnos en las últimas dos semanas. Auscultación con murmullo pulmonar conservado sin sibilancias audibles en reposo.',
      sharedSymptoms: ['Tos matutina escasa', 'Tolerancia al ejercicio en aumento', 'Sin disnea nocturna'],
      indications: [
        'Continuar Budesonida/Formoterol 160/4.5 mcg: 1 puff cada 12 horas.',
        'Mantener inhalador de rescate a mano en caso de ejercicio al aire libre.',
        'Registrar evolución semanal en el portal MedDetect.',
      ],
      linkedStudies: ['EST-2026-8812 (RX Tórax AP)', 'EST-2026-8940 (Espirometría)'],
      nextSteps: 'Control presencial en 3 meses con nueva espirometría basal.',
      isPublished: true,
      publishedDate: DateTime(2026, 10, 18, 12, 15),
    ),
    PatientConsultationItem(
      id: 'cns_2026_089',
      date: DateTime(2026, 10, 2, 9, 15),
      doctorName: 'Dr. Roberto Mendoza',
      specialty: 'Medicina Interna',
      institution: 'Hospital Clínico Central • Unidad de Triaje Respiratorio',
      summary: 'Atención por cuadro de 5 días de evolución caracterizado por tos seca espasmódica y sensación de opresión torácica desencadenada por exposición al frío. Se descarta proceso infeccioso bacteriano agudo.',
      sharedSymptoms: ['Tos seca irritativa', 'Opresión retroesternal leve', 'Disnea mMRC grado 2'],
      indications: [
        'Solicitar Radiografía de Tórax AP y Espirometría basal.',
        'Iniciar esquema broncodilatador de acción corta provisional.',
        'Evitar cambios bruscos de temperatura.',
      ],
      linkedStudies: ['EST-2026-8812 (Solicitud inicial de imagen)'],
      nextSteps: 'Derivación preferente con Dra. Valenzuela para confirmación y plan de mantenimiento.',
      isPublished: true,
      publishedDate: DateTime(2026, 10, 2, 10, 00),
    ),
  ];

  final List<PatientStudyItem> _studies = [
    PatientStudyItem(
      id: 'std_001',
      code: 'EST-2026-8812',
      title: 'Radiografía de Tórax AP Digital',
      requestedDate: DateTime(2026, 10, 2),
      performedDate: DateTime(2026, 10, 5, 14, 20),
      modality: 'Rayos X (RX)',
      department: 'Imagenología y Radiodiagnóstico Central',
      status: StudyStatus.informeDisponible,
      isImageAuthorized: true,
      imageUrl: '/api/v1/studies/img_003/image',
      gradCamUrl: '/api/v1/studies/img_003/gradcam',
      hasGradCam: true,
      medicalReport: 'Estructuras óseas de la caja torácica sin alteraciones traumáticas ni focales. Silueta cardiaca dentro de límites normales. Campos pulmonares bien expandidos con discreto engrosamiento peribronquial bibasal, hallazgo compatible con hiperreactividad bronquial/asma. Sin evidencia de consolidaciones alveolares activas, derrames pleurales ni neumotórax. Senos costofrénicos libres.',
      labFindings: [],
      aiAnalysisAuthorized: true,
      aiFindings: 'MedDetect AI ResNet-50 (v2.4): Probabilidad Normal 88.4%, Infiltrado/Opacidad 11.2%, Masa/Nódulo <0.4%. Lóbulo de atención: Peribronquial basal derecho.',
      aiSimpleLanguageExplanation: 'Tu radiografía muestra los pulmones bien expandidos y sin líquido ni neumonía. Solamente se observa un leve engrosamiento alrededor de los bronquios, lo cual es típico de las personas con asma cuando reaccionan al frío o a alergias. Tu corazón y costillas están completamente normales.',
      publishedDate: DateTime(2026, 10, 6, 10, 30),
      publishedBy: 'Dra. Camila Valenzuela (Facultativa autorizante)',
      canDownloadPdf: true,
    ),
    PatientStudyItem(
      id: 'std_002',
      code: 'EST-2026-8940',
      title: 'Espirometría Computarizada con Test Broncodilatador',
      requestedDate: DateTime(2026, 10, 2),
      performedDate: DateTime(2026, 10, 12, 10, 00),
      modality: 'Función Pulmonar',
      department: 'Laboratorio de Fisiología Respiratoria',
      status: StudyStatus.informeDisponible,
      isImageAuthorized: false,
      medicalReport: 'Prueba con criterios de aceptabilidad y repetibilidad según ATS/ERS. Basal: FVC 4.10 L (85%), FEV1 3.12 L (78%), FEV1/FVC 76.1%. Post-Broncodilatador (Salbutamol 400 mcg): FEV1 3.56 L (+440 ml, +14.1%). Conclusión: Patrón obstructivo ventilatorio leve con respuesta broncodilatadora significativa.',
      labFindings: [
        LabFindingItem(testName: 'FEV1 Basal', result: '3.12', referenceRange: '3.80 - 4.50', unit: 'Litros', isAbnormal: true),
        LabFindingItem(testName: 'FEV1 Post-BD', result: '3.56 (+14%)', referenceRange: '> 12% incremento', unit: 'L / %', isAbnormal: false),
        LabFindingItem(testName: 'FVC', result: '4.10', referenceRange: '3.90 - 4.80', unit: 'Litros'),
        LabFindingItem(testName: 'Relación FEV1/FVC', result: '76.1', referenceRange: '70.0 - 85.0', unit: '%'),
      ],
      aiAnalysisAuthorized: true,
      aiFindings: 'Clasificación de espirometría: Reversibilidad positiva acorde a fenotipo asmático. Calidad grado A.',
      aiSimpleLanguageExplanation: 'Este examen midió cuánta cantidad de aire entra y sale de tus pulmones. Demostró que tus bronquios responden muy bien al medicamento inhalador, abriéndose un 14% más tras aplicarlo, lo que confirma que el tratamiento con inhalador es el adecuado para ti.',
      publishedDate: DateTime(2026, 10, 13, 16, 00),
      publishedBy: 'Dra. Camila Valenzuela',
      canDownloadPdf: true,
    ),
    PatientStudyItem(
      id: 'std_003',
      code: 'EST-2026-9021',
      title: 'Gasometría Arterial y Perfil Bioquímico',
      requestedDate: DateTime(2026, 10, 18),
      performedDate: DateTime(2026, 10, 21, 8, 30),
      modality: 'Laboratorio Clínico',
      department: 'Laboratorio de Urgencias y Análisis Crítico',
      status: StudyStatus.enRevision,
      isImageAuthorized: false,
      medicalReport: null, // No publicado todavía para el paciente según regla de acceso
      labFindings: [],
      aiAnalysisAuthorized: false,
      publishedDate: null,
      publishedBy: null,
      canDownloadPdf: false,
    ),
    PatientStudyItem(
      id: 'std_004',
      code: 'EST-2026-9104',
      title: 'TAC de Tórax de Alta Resolución (HRCT)',
      requestedDate: DateTime(2026, 10, 22),
      modality: 'Tomografía Computarizada',
      department: 'Servicio de Tomografía e Imagen Seccional',
      status: StudyStatus.solicitado,
      isImageAuthorized: false,
      publishedDate: null,
      publishedBy: null,
      canDownloadPdf: false,
    ),
  ];

  final List<PatientSymptomLogItem> _symptomLogs = [
    PatientSymptomLogItem(
      id: 'sym_001',
      timestamp: DateTime.now().subtract(const Duration(days: 1, hours: 3)),
      symptoms: ['Tos leve al despertar', 'Sensación de aire frío en garganta'],
      mmrcGrade: 1,
      intensityScore: 3,
      perceivedEvolution: 'Mejor',
      observations: 'Pude trotar 20 minutos suavemente sin usar el inhalador de rescate.',
      isDraft: false,
      reviewedByDoctor: true,
      doctorFeedback: 'Excelente progreso, Carlos. Mantén el registro de actividad física.',
    ),
    PatientSymptomLogItem(
      id: 'sym_002',
      timestamp: DateTime.now().subtract(const Duration(days: 4, hours: 8)),
      symptoms: ['Tos seca', 'Opresión torácica leve'],
      mmrcGrade: 2,
      intensityScore: 5,
      perceivedEvolution: 'Igual',
      observations: 'Hubo alta polución ambiental en la ciudad. Sentí carraspeo en la tarde.',
      isDraft: false,
      reviewedByDoctor: true,
      doctorFeedback: 'Recuerda usar mascarilla en días de preemergencia ambiental.',
    ),
    PatientSymptomLogItem(
      id: 'sym_003',
      timestamp: DateTime.now().subtract(const Duration(days: 10, hours: 2)),
      symptoms: ['Tos frecuente', 'Disnea al subir escaleras', 'Sibilancias nocturnas'],
      mmrcGrade: 2,
      intensityScore: 6,
      perceivedEvolution: 'Peor',
      observations: 'Dificultad para conciliar el sueño por silbido en el pecho antes de la consulta.',
      isDraft: false,
      reviewedByDoctor: true,
      doctorFeedback: 'Revisado en consulta del 18/10. Se ajustó dosis de mantenimiento.',
    ),
  ];

  PatientSymptomLogItem _currentDraft = PatientSymptomLogItem(
    id: 'sym_draft_active',
    timestamp: DateTime.now(),
    symptoms: ['Tos ocasional'],
    mmrcGrade: 1,
    intensityScore: 2,
    perceivedEvolution: 'Mejor',
    observations: '',
    isDraft: true,
  );

  final List<PatientDocumentItem> _documents = [
    PatientDocumentItem(
      id: 'doc_001',
      title: 'Informe Radiológico Oficial — RX Tórax AP',
      category: 'published',
      fileType: 'PDF',
      date: DateTime(2026, 10, 6),
      sizeBytes: 1420000,
      statusDescription: 'Publicado y firmado digitalmente por Dra. Camila Valenzuela',
      provenance: 'Servicio de Radiología • Hospital Clínico Central',
      downloadAllowed: true,
      previewExcerpt: 'Estructuras óseas normales. Sin consolidaciones ni derrame. Engrosamiento peribronquial leve compatible con asma.',
    ),
    PatientDocumentItem(
      id: 'doc_002',
      title: 'Receta Médica Electrónica — Budesonida/Formoterol',
      category: 'published',
      fileType: 'PDF',
      date: DateTime(2026, 10, 18),
      sizeBytes: 420000,
      statusDescription: 'Vigente hasta el 18/01/2027 en Farmacia Central',
      provenance: 'Policlínico de Neumología',
      downloadAllowed: true,
      previewExcerpt: 'Budesonida/Formoterol 160/4.5 mcg polvo inhalatorio. 1 inhalación c/12h por 90 días.',
    ),
    PatientDocumentItem(
      id: 'doc_003',
      title: 'Certificado de Aptitud Laboral Respiratoria',
      category: 'published',
      fileType: 'PDF',
      date: DateTime(2026, 10, 19),
      sizeBytes: 680000,
      statusDescription: 'Autorizado para presentación laboral',
      provenance: 'Dirección Médica Hospital Clínico Central',
      downloadAllowed: true,
      previewExcerpt: 'Se certifica que don Carlos Andrés Silva se encuentra en tratamiento controlado para asma bronquial, apto para labores administrativas.',
    ),
    PatientDocumentItem(
      id: 'doc_004',
      title: 'Espirometría Previa (Centro Médico Los Andes 2025)',
      category: 'uploaded',
      fileType: 'PDF',
      date: DateTime(2026, 9, 28),
      sizeBytes: 2100000,
      statusDescription: 'Subido por el paciente para antecedentes clínicos',
      provenance: 'Aportado por Carlos Andrés Silva',
      downloadAllowed: true,
      previewExcerpt: 'Estudio previo comparativo del año 2025 aportado por el paciente.',
    ),
    PatientDocumentItem(
      id: 'doc_005',
      title: 'Pruebas Cutáneas Prick Test Alergológico (2024)',
      category: 'uploaded',
      fileType: 'JPEG',
      date: DateTime(2026, 9, 28),
      sizeBytes: 3400000,
      statusDescription: 'Comprobante fotográfico aportado por el paciente',
      provenance: 'Aportado por Carlos Andrés Silva',
      downloadAllowed: true,
      previewExcerpt: 'Panel de alergenos ambientales: Positividad Dermatophagoides pteronyssinus (+++).',
    ),
    PatientDocumentItem(
      id: 'doc_006',
      title: 'Informe de Laboratorio Externo (Inmunoglobulina E)',
      category: 'in_review',
      fileType: 'PDF',
      date: DateTime(2026, 10, 20),
      sizeBytes: 890000,
      statusDescription: 'En proceso de verificación técnica por el equipo de laboratorio',
      provenance: 'En recepción y convalidación',
      downloadAllowed: true,
      previewExcerpt: 'Documento en cola de cotejo de procedencia y firma electrónica.',
    ),
  ];

  final List<PatientNotificationItem> _notifications = [
    PatientNotificationItem(
      id: 'notif_001',
      title: 'Nuevo informe médico disponible',
      message: 'La Dra. Camila Valenzuela ha autorizado la publicación del informe de tu Radiografía de Tórax AP.',
      category: 'report',
      timestamp: DateTime.now().subtract(const Duration(hours: 2, minutes: 15)),
      isRead: false,
      targetRoute: '/patient/studies',
    ),
    PatientNotificationItem(
      id: 'notif_002',
      title: 'Seguimiento clínico solicitado',
      message: 'Tienes pendiente tu registro de evolución respiratoria semanal en "Mi evolución".',
      category: 'tracking',
      timestamp: DateTime.now().subtract(const Duration(hours: 6)),
      isRead: false,
      targetRoute: '/patient/evolution',
    ),
    PatientNotificationItem(
      id: 'notif_003',
      title: 'Nueva indicación médica publicada',
      message: 'Se han incorporado las recomendaciones de la consulta del 18 de octubre a tu ficha.',
      category: 'indication',
      timestamp: DateTime.now().subtract(const Duration(days: 4)),
      isRead: true,
      targetRoute: '/patient/consultations',
    ),
    PatientNotificationItem(
      id: 'notif_004',
      title: 'Aviso de seguridad institucional',
      message: 'Inicio de sesión verificado desde Chrome Windows el día 22/10/2026.',
      category: 'security',
      timestamp: DateTime.now().subtract(const Duration(days: 5)),
      isRead: true,
      targetRoute: '/patient/privacy',
    ),
  ];

  final List<PatientConsentItem> _consents = [
    PatientConsentItem(
      id: 'cns_01',
      title: 'Consentimiento para Consulta de Información Clínica y Portal Web',
      description: 'Autoriza el almacenamiento seguro de tu expediente y el acceso a informes, imágenes y recetas a través de la plataforma web MedDetect.',
      version: 'v2.1 (Aprobada por Comité de Ética)',
      acceptedDate: DateTime(2026, 1, 10),
      isActive: true,
    ),
    PatientConsentItem(
      id: 'cns_02',
      title: 'Consentimiento para Análisis de Apoyo Clínico por Inteligencia Artificial',
      description: 'Permite que modelos de IA certificados procesen tus imágenes radiológicas como herramienta explicativa sujeta siempre a validación facultativa.',
      version: 'v1.4',
      acceptedDate: DateTime(2026, 1, 10),
      isActive: true,
    ),
    PatientConsentItem(
      id: 'cns_03',
      title: 'Uso de Asistente de Voz y Procesamiento Transitorio de Audio',
      description: 'Permite interactuar por comandos de voz y dictado de síntomas. Las grabaciones son transitorias y no se almacenan permanentemente sin permiso.',
      version: 'v1.0',
      acceptedDate: DateTime(2026, 2, 14),
      isActive: true,
    ),
  ];

  final List<PatientSessionItem> _sessions = [
    PatientSessionItem(
      id: 'ses_01',
      device: 'PC de Escritorio (Windows 11)',
      browser: 'Google Chrome 130.0',
      ipAddress: '190.161.44.12 (Santiago, Chile)',
      lastActive: DateTime.now(),
      isCurrent: true,
    ),
    PatientSessionItem(
      id: 'ses_02',
      device: 'Smartphone Galaxy S23 (Android 14)',
      browser: 'MedDetect Mobile Web',
      ipAddress: '190.161.44.89 (Santiago, Chile)',
      lastActive: DateTime.now().subtract(const Duration(days: 1, hours: 4)),
      isCurrent: false,
    ),
    PatientSessionItem(
      id: 'ses_03',
      device: 'iPad Air 5th Gen (iPadOS 17.5)',
      browser: 'Safari Mobile',
      ipAddress: '186.105.12.33 (Valparaíso, Chile)',
      lastActive: DateTime.now().subtract(const Duration(days: 5)),
      isCurrent: false,
    ),
  ];

  // Getters
  PatientProfileData get profile => _profile;
  List<PatientHealthItem> get healthItems => List.unmodifiable(_healthItems);
  List<PatientConsultationItem> get consultations => List.unmodifiable(_consultations);
  List<PatientStudyItem> get studies => List.unmodifiable(_studies);
  List<PatientSymptomLogItem> get symptomLogs => List.unmodifiable(_symptomLogs);
  PatientSymptomLogItem get currentDraft => _currentDraft;
  List<PatientDocumentItem> get documents => List.unmodifiable(_documents);
  List<PatientNotificationItem> get notifications => List.unmodifiable(_notifications);
  int get unreadNotificationsCount => _notifications.where((n) => !n.isRead).length;
  List<PatientConsentItem> get consents => List.unmodifiable(_consents);
  List<PatientSessionItem> get sessions => List.unmodifiable(_sessions);

  // Quick stats
  int get availableStudiesCount => _studies.where((s) => s.status == StudyStatus.informeDisponible).length;
  int get pendingStudiesCount => _studies.where((s) => s.status != StudyStatus.informeDisponible).length;
  int get publishedDocumentsCount => _documents.where((d) => d.category == 'published').length;

  // Actions
  void updateProfile(PatientProfileData updated) {
    _profile = updated;
    _apiClient
        .put(
          ApiEndpoints.patientPortalProfile(_patientId),
          body: {
            'phone': updated.phone,
            'email': updated.email,
            'address': updated.address,
          },
        )
        .catchError((_) => null);
    notifyListeners();
  }

  void updateDraft({
    List<String>? symptoms,
    int? mmrcGrade,
    int? intensityScore,
    String? perceivedEvolution,
    String? observations,
  }) {
    _currentDraft = _currentDraft.copyWith(
      timestamp: DateTime.now(),
      symptoms: symptoms ?? _currentDraft.symptoms,
      mmrcGrade: mmrcGrade ?? _currentDraft.mmrcGrade,
      intensityScore: intensityScore ?? _currentDraft.intensityScore,
      perceivedEvolution: perceivedEvolution ?? _currentDraft.perceivedEvolution,
      observations: observations ?? _currentDraft.observations,
    );
    notifyListeners();
  }

  void submitCurrentDraft() {
    final newLog = PatientSymptomLogItem(
      id: 'sym_${DateTime.now().millisecondsSinceEpoch}',
      timestamp: DateTime.now(),
      symptoms: List.from(_currentDraft.symptoms),
      mmrcGrade: _currentDraft.mmrcGrade,
      intensityScore: _currentDraft.intensityScore,
      perceivedEvolution: _currentDraft.perceivedEvolution,
      observations: _currentDraft.observations,
      isDraft: false,
      reviewedByDoctor: false,
    );
    _symptomLogs.insert(0, newLog);

    _apiClient
        .post(
          ApiEndpoints.patientPortalSymptomLogs(_patientId),
          body: {
            'id': newLog.id,
            'symptoms': newLog.symptoms,
            'mmrc_grade': newLog.mmrcGrade,
            'intensity_score': newLog.intensityScore,
            'perceived_evolution': newLog.perceivedEvolution,
            'observations': newLog.observations,
          },
        )
        .catchError((_) => null);

    // Reset draft
    _currentDraft = PatientSymptomLogItem(
      id: 'sym_draft_${DateTime.now().millisecondsSinceEpoch}',
      timestamp: DateTime.now(),
      symptoms: ['Tos leve'],
      mmrcGrade: 1,
      intensityScore: 2,
      perceivedEvolution: 'Estable',
      observations: '',
      isDraft: true,
    );
    notifyListeners();
  }

  void addDocument({
    required String title,
    required String category,
    required String fileType,
    required int sizeBytes,
    required String excerpt,
    String? fileName,
    String? fileBase64,
  }) {
    final doc = PatientDocumentItem(
      id: 'doc_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      category: category,
      fileType: fileType,
      date: DateTime.now(),
      sizeBytes: sizeBytes,
      statusDescription: category == 'uploaded'
          ? 'Subido por el paciente • Pendiente de revisión médica'
          : 'En proceso de verificación técnica',
      provenance: 'Aportado por ${_profile.fullName}',
      downloadAllowed: true,
      previewExcerpt: excerpt,
    );
    _documents.insert(0, doc);

    _apiClient
        .post(
          ApiEndpoints.patientPortalDocuments(_patientId),
          body: {
            'id': doc.id,
            'title': doc.title,
            'category': doc.category,
            'file_type': doc.fileType,
            'file_format': doc.fileType,
            'file_name': fileName,
            'file_base64': fileBase64,
            'size_bytes': doc.sizeBytes,
            'status_description': doc.statusDescription,
            'provenance': doc.provenance,
            'preview_excerpt': doc.previewExcerpt,
          },
        )
        .catchError((_) => null);

    notifyListeners();
  }

  void markNotificationAsRead(String id) {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx >= 0) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      _apiClient.put(ApiEndpoints.markNotificationRead(id)).catchError((_) => null);
      notifyListeners();
    }
  }

  void markAllNotificationsAsRead() {
    for (int i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    _apiClient.put(ApiEndpoints.markAllNotificationsRead).catchError((_) => null);
    notifyListeners();
  }

  void toggleConsent(String id) {
    final idx = _consents.indexWhere((c) => c.id == id);
    if (idx >= 0) {
      _consents[idx] = _consents[idx].copyWith(isActive: !_consents[idx].isActive);
      notifyListeners();
    }
  }

  void terminateSession(String id) {
    _sessions.removeWhere((s) => s.id == id && !s.isCurrent);
    notifyListeners();
  }

  /// Registra el progreso recabado por Pulmi IA, genera un nuevo Informe Clínico de IA
  /// y lo guarda automáticamente tanto en el Portal del Paciente como en las Consultas del Médico (y PostgreSQL).
  void recordPulmiAiProgressReport({
    required String patientMessage,
    required String perceivedEvolution,
    required int mmrcGrade,
    required int intensityScore,
    required List<String> extractedSymptoms,
    required String clinicalSummaryForDoctor,
    required String aiImpression,
    required String aiPlanSuggestion,
    int? oxygenSaturation,
    double? temperature,
    bool alreadySavedInBackend = false,
  }) {
    final now = DateTime.now();

    // 1. Guardar en bitácora de evolución del paciente
    final newLog = PatientSymptomLogItem(
      id: 'sym_pulmi_${now.millisecondsSinceEpoch}',
      timestamp: now,
      symptoms: extractedSymptoms.isNotEmpty ? extractedSymptoms : ['Reporte conversacional a Pulmi IA'],
      mmrcGrade: mmrcGrade,
      intensityScore: intensityScore,
      perceivedEvolution: perceivedEvolution,
      observations: 'Recabado por Pulmi IA: "$patientMessage"',
      isDraft: false,
      reviewedByDoctor: false,
      doctorFeedback: 'Informe IA generado automáticamente por Pulmi y enviado a la Dra. Valenzuela.',
    );
    _symptomLogs.insert(0, newLog);

    // 2. Generar Documento de Informe Evolutivo IA en "Mis documentos"
    final doc = PatientDocumentItem(
      id: 'doc_pulmi_${now.millisecondsSinceEpoch}',
      title: 'Informe Evolutivo de IA (Pulmi) — Evolución: $perceivedEvolution',
      category: 'published',
      fileType: 'PDF',
      date: now,
      sizeBytes: 540000,
      statusDescription: 'Generado por Pulmi IA y enviado a la bandeja de Consultas del Médico',
      provenance: 'Motor Clínico Pulmi IA (Whisper + Ollama)',
      downloadAllowed: true,
      previewExcerpt: clinicalSummaryForDoctor,
    );
    _documents.insert(0, doc);

    // 3. Agregar resumen en "Mis consultas"
    final patConsult = PatientConsultationItem(
      id: 'cns_pulmi_${now.millisecondsSinceEpoch}',
      date: now,
      doctorName: 'Pulmi IA → Dra. Camila Valenzuela',
      specialty: 'Pre-Consulta Automatizada por IA Respiratoria',
      institution: 'Plataforma Inteligente MedDetect',
      summary: clinicalSummaryForDoctor,
      sharedSymptoms: extractedSymptoms,
      indications: [
        aiImpression,
        aiPlanSuggestion,
      ],
      linkedStudies: ['EST-2026-8812 (RX Tórax AP)', 'EST-2026-8940 (Espirometría)'],
      nextSteps: 'Informe disponible en la bandeja de Consultas Médicas de la Dra. Valenzuela.',
      isPublished: true,
      publishedDate: now,
    );
    _consultations.insert(0, patConsult);

    // 4. ENVIAR A LA BANDEJA DE CONSULTAS DEL DOCTOR Y GUARDAR EN POSTGRESQL
    final doctorConsultation = ConsultationModel(
      id: 'cst_pulmi_${now.millisecondsSinceEpoch}',
      patientId: 'pat_004',
      patientName: 'Carlos Morales Vega',
      doctorId: 'usr_doc_001',
      doctorName: 'Dra. Camila Valenzuela (Asistido por Pulmi IA)',
      dateTime: now,
      status: perceivedEvolution == 'Peor'
          ? ConsultationStatus.pendingReview
          : ConsultationStatus.inProgress,
      chiefComplaint: '[Informe Pulmi IA - Evolución $perceivedEvolution]: $patientMessage',
      symptoms: extractedSymptoms
          .map(
            (s) => RespiratorySymptom(
              code: 'SYMP_PULMI',
              name: s,
              severity: perceivedEvolution == 'Peor' ? 'severe' : 'mild',
              daysOfEvolution: 1,
            ),
          )
          .toList(),
      clinicalHistoryNotes: clinicalSummaryForDoctor,
      temperature: temperature ?? 36.7,
      oxygenSaturation: oxygenSaturation ?? (perceivedEvolution == 'Peor' ? 92 : 97),
      heartRate: 78,
      respiratoryRate: perceivedEvolution == 'Peor' ? 22 : 16,
      physicalExamination: 'Entrevista telemática estructurada por Pulmi IA (Disnea mMRC $mmrcGrade, Intensidad $intensityScore/10).',
      requiresXRay: perceivedEvolution == 'Peor',
      clinicalImpression: aiImpression,
      plan: aiPlanSuggestion,
      isConfirmedByDoctor: false,
    );
    if (!alreadySavedInBackend) {
      ConsultationRepository().saveConsultation(doctorConsultation);
    }

    // 5. Actualizar estado y actividad del paciente en PatientRepository + PostgreSQL
    PatientRepository.updatePatientActivity(
      'pat_004',
      lastActivity: 'Nuevo Informe IA generado por Pulmi ($perceivedEvolution): ${extractedSymptoms.join(", ")}',
      trackingStatus: perceivedEvolution == 'Peor'
          ? 'Alerta reportada a Pulmi IA'
          : 'En seguimiento activo (Informe Pulmi IA)',
    );

    notifyListeners();
  }

  void setFontSizeScale(double scale) {
    _profile = _profile.copyWith(fontSizeScale: scale);
    notifyListeners();
  }

  void toggleHighContrast() {
    _profile = _profile.copyWith(highContrast: !_profile.highContrast);
    notifyListeners();
  }

  void toggleReducedMotion() {
    _profile = _profile.copyWith(reducedMotion: !_profile.reducedMotion);
    notifyListeners();
  }
}
