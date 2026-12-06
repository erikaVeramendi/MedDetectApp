import 'package:flutter/material.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../consultation/data/consultation_repository.dart';
import '../../consultation/domain/consultation_model.dart';
import '../../patients/data/patient_repository.dart';
import '../domain/patient_portal_models.dart';

class PatientPortalRepository extends ChangeNotifier {
  final ApiClient _apiClient = ApiClient.instance;
  String _patientId = '';
  bool _isLoading = false;
  String? _lastError;

  String get activePatientId => _patientId;
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  PatientPortalRepository();

  void setActivePatientId(String patientId) {
    final clean = patientId.trim();
    if (clean.isEmpty) return;
    final changed = clean != _patientId;
    _patientId = clean;
    if (changed) {
      _clearLists();
      notifyListeners();
    }
    syncFromBackend();
  }

  void clearSessionData() {
    _patientId = '';
    _lastError = null;
    _profile = _emptyProfile();
    _clearLists();
    notifyListeners();
  }

  void _clearLists() {
    _healthItems.clear();
    _consultations.clear();
    _studies.clear();
    _symptomLogs.clear();
    _documents.clear();
    _notifications.clear();
    _consents.clear();
    _sessions.clear();
  }

  static PatientProfileData _emptyProfile() => PatientProfileData(
        id: '',
        fullName: '',
        nationalId: '',
        medicalRecordNumber: '',
        birthDate: DateTime(1990, 1, 1),
        gender: '',
        phone: '',
        email: '',
        address: '',
        emergencyContactName: '',
        emergencyContactPhone: '',
        bloodType: '',
        fontSizeScale: 1.0,
        highContrast: false,
        reducedMotion: false,
        voiceSpeed: 1.0,
        notifyByEmail: true,
        notifyByPush: true,
        notifyBySms: false,
      );

  PatientProfileData _profile = _emptyProfile();
  final List<PatientHealthItem> _healthItems = [];
  final List<PatientConsultationItem> _consultations = [];
  final List<PatientStudyItem> _studies = [];
  final List<PatientSymptomLogItem> _symptomLogs = [];
  final List<PatientDocumentItem> _documents = [];
  final List<PatientNotificationItem> _notifications = [];
  final List<PatientConsentItem> _consents = [];
  final List<PatientSessionItem> _sessions = [];

  PatientSymptomLogItem _currentDraft = PatientSymptomLogItem(
    id: 'sym_draft_new',
    timestamp: DateTime.now(),
    symptoms: const [],
    mmrcGrade: 1,
    intensityScore: 2,
    perceivedEvolution: 'Estable',
    observations: '',
    isDraft: true,
  );

  Future<void> syncFromBackend() async {
    if (_patientId.isEmpty ||
        _apiClient.jwtToken == null ||
        _apiClient.jwtToken!.isEmpty) {
      return;
    }

    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      final res = await _apiClient.get(ApiEndpoints.patientPortalSummary(_patientId));
      if (res is Map<String, dynamic>) {
        final prof = res['profile'] ?? res['patient'];
        if (prof is Map<String, dynamic>) {
          final fullName = prof['full_name']?.toString() ??
              '${prof['first_name'] ?? ''} ${prof['last_name'] ?? ''}'.trim();
          final parsedBirth = DateTime.tryParse(prof['birth_date']?.toString() ?? '');
          _profile = PatientProfileData(
            id: prof['id']?.toString() ?? _patientId,
            fullName: fullName,
            nationalId: prof['national_id']?.toString() ?? '',
            medicalRecordNumber: prof['medical_record_number']?.toString() ?? '',
            birthDate: parsedBirth ?? _profile.birthDate,
            gender: prof['gender']?.toString() ?? '',
            phone: prof['phone']?.toString() ?? '',
            email: prof['email']?.toString() ?? '',
            address: prof['address']?.toString() ?? '',
            emergencyContactName: _profile.emergencyContactName,
            emergencyContactPhone: _profile.emergencyContactPhone,
            bloodType: _profile.bloodType,
            fontSizeScale: _profile.fontSizeScale,
            highContrast: _profile.highContrast,
            reducedMotion: _profile.reducedMotion,
            voiceSpeed: _profile.voiceSpeed,
            notifyByEmail: _profile.notifyByEmail,
            notifyByPush: _profile.notifyByPush,
            notifyBySms: _profile.notifyBySms,
          );

          // Construir resumen clínico real desde los antecedentes en PostgreSQL
          _healthItems.clear();
          final now = DateTime.now();
          if (prof['has_asthma'] == true) {
            _healthItems.add(
              PatientHealthItem(
                id: 'hlth_asthma',
                category: 'Condición Respiratoria',
                title: 'Asma Bronquial',
                value: 'Registrado en ficha clínica',
                details: prof['tracking_status']?.toString() ?? 'En seguimiento médico',
                provenance: DataProvenance.registeredByDoctor,
                date: now,
                authorName: 'Ficha Clínica MedDetect',
              ),
            );
          }
          if (prof['has_copd'] == true) {
            _healthItems.add(
              PatientHealthItem(
                id: 'hlth_copd',
                category: 'Condición Respiratoria',
                title: 'EPOC',
                value: 'Registrado en ficha clínica',
                details: prof['tracking_status']?.toString() ?? 'En seguimiento médico',
                provenance: DataProvenance.registeredByDoctor,
                date: now,
                authorName: 'Ficha Clínica MedDetect',
              ),
            );
          }
          final allergies = prof['allergy_notes']?.toString().trim() ?? '';
          if (allergies.isNotEmpty) {
            _healthItems.add(
              PatientHealthItem(
                id: 'hlth_allergies',
                category: 'Alergias Verificadas',
                title: allergies,
                value: 'Registrado en PostgreSQL',
                details: 'Verificar antes de prescribir medicación.',
                provenance: DataProvenance.registeredByDoctor,
                date: now,
                authorName: 'Ficha Clínica MedDetect',
              ),
            );
          }
        }

        // Consultas desde PostgreSQL
        final consultsRaw = res['consultations'];
        if (consultsRaw is List) {
          final parsedConsults = <PatientConsultationItem>[];
          for (final item in consultsRaw) {
            if (item is Map<String, dynamic>) {
              final rawSyms = (item['symptoms'] as List? ?? [])
                  .map((s) => s is Map ? (s['name']?.toString() ?? '') : s.toString())
                  .where((s) => s.isNotEmpty)
                  .toList();
              final planText = item['plan']?.toString() ?? '';
              final indications = planText
                  .split('\n')
                  .map((l) => l.trim())
                  .where((l) => l.isNotEmpty)
                  .toList();
              parsedConsults.add(
                PatientConsultationItem(
                  id: item['id']?.toString() ?? '',
                  date: DateTime.tryParse(item['date_time']?.toString() ?? '') ?? DateTime.now(),
                  doctorName: item['doctor_name']?.toString() ?? 'Equipo Médico MedDetect',
                  specialty: 'Neumología y Patologías Respiratorias',
                  institution: 'Hospital Clínico Central',
                  summary: (item['clinical_impression'] ?? item['chief_complaint'])?.toString() ?? '',
                  sharedSymptoms: rawSyms,
                  indications: indications,
                  linkedStudies: item['study_id'] != null ? [item['study_id'].toString()] : const [],
                  nextSteps: item['status']?.toString() ?? '',
                  isPublished: true,
                  publishedDate: DateTime.tryParse(item['date_time']?.toString() ?? '') ?? DateTime.now(),
                ),
              );
            }
          }
          _consultations
            ..clear()
            ..addAll(parsedConsults);
        }

        // Estudios imagenológicos desde PostgreSQL
        final studiesRaw = res['image_studies'] ?? res['studies'];
        if (studiesRaw is List) {
          final parsedStudies = <PatientStudyItem>[];
          for (final item in studiesRaw) {
            if (item is Map<String, dynamic>) {
              final rawImg = (item['image_url'] ?? item['file_path'])?.toString();
              final rawGrad = (item['gradcam_url'] ?? item['gradcam_heatmap_path'])?.toString();
              final valStatus = item['doctor_validation_status']?.toString() ?? 'validated';
              parsedStudies.add(
                PatientStudyItem(
                  id: item['id']?.toString() ?? '',
                  code: item['code']?.toString() ?? item['id']?.toString() ?? '',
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
                  publishedBy: item['published_by']?.toString() ?? 'Equipo Médico MedDetect',
                  canDownloadPdf: true,
                ),
              );
            }
          }
          _studies
            ..clear()
            ..addAll(parsedStudies);
        }

        // Bitácora de síntomas desde PostgreSQL
        final logsRaw = res['symptom_logs'];
        if (logsRaw is List) {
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
                  id: item['id']?.toString() ?? '',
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
          _symptomLogs
            ..clear()
            ..addAll(parsedLogs);
        }

        // Documentos desde PostgreSQL
        final docsRaw = res['documents'];
        if (docsRaw is List) {
          final parsedDocs = <PatientDocumentItem>[];
          for (final item in docsRaw) {
            if (item is Map<String, dynamic>) {
              parsedDocs.add(
                PatientDocumentItem(
                  id: item['id']?.toString() ?? '',
                  title: item['title']?.toString() ?? 'Documento Clínico',
                  category: item['category']?.toString() ?? 'published',
                  fileType: (item['file_format'] ?? item['file_type'])?.toString() ?? 'PDF',
                  date: DateTime.tryParse((item['uploaded_at'] ?? item['created_at'])?.toString() ?? '') ??
                      DateTime.now(),
                  sizeBytes: (item['size_bytes'] as num?)?.toInt() ?? 0,
                  statusDescription: item['status_description']?.toString() ?? 'Disponible en el portal',
                  provenance: (item['uploaded_by'] ?? item['provenance'])?.toString() ?? 'MedDetect',
                  downloadAllowed: item['download_allowed'] as bool? ?? true,
                  previewExcerpt: item['preview_excerpt']?.toString() ?? '',
                ),
              );
            }
          }
          _documents
            ..clear()
            ..addAll(parsedDocs);
        }

        // Notificaciones desde PostgreSQL
        final notifsRaw = res['notifications'];
        if (notifsRaw is List) {
          final parsedNotifs = <PatientNotificationItem>[];
          for (final item in notifsRaw) {
            if (item is Map<String, dynamic>) {
              parsedNotifs.add(
                PatientNotificationItem(
                  id: item['id']?.toString() ?? '',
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
          _notifications
            ..clear()
            ..addAll(parsedNotifs);
        }
      }
    } catch (e) {
      _lastError = 'No se pudo sincronizar con el servidor MedDetect.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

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

  int get availableStudiesCount => _studies.where((s) => s.status == StudyStatus.informeDisponible).length;
  int get pendingStudiesCount => _studies.where((s) => s.status != StudyStatus.informeDisponible).length;
  int get publishedDocumentsCount => _documents.where((d) => d.category == 'published').length;

  Future<void> updateProfile(PatientProfileData updated) async {
    await _apiClient.put(
      ApiEndpoints.patientPortalProfile(_patientId),
      body: {
        'phone': updated.phone,
        'email': updated.email,
        'address': updated.address,
      },
    );
    _profile = updated;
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

  Future<void> submitCurrentDraft() async {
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

    await _apiClient.post(
      ApiEndpoints.patientPortalSymptomLogs(_patientId),
      body: {
        'id': newLog.id,
        'symptoms': newLog.symptoms,
        'mmrc_grade': newLog.mmrcGrade,
        'intensity_score': newLog.intensityScore,
        'perceived_evolution': newLog.perceivedEvolution,
        'observations': newLog.observations,
      },
    );

    _symptomLogs.insert(0, newLog);
    _currentDraft = PatientSymptomLogItem(
      id: 'sym_draft_${DateTime.now().millisecondsSinceEpoch}',
      timestamp: DateTime.now(),
      symptoms: const [],
      mmrcGrade: 1,
      intensityScore: 2,
      perceivedEvolution: 'Estable',
      observations: '',
      isDraft: true,
    );
    notifyListeners();
  }

  Future<void> addDocument({
    required String title,
    required String category,
    required String fileType,
    required int sizeBytes,
    required String excerpt,
    String? fileName,
    String? fileBase64,
  }) async {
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

    await _apiClient.post(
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
    );

    _documents.insert(0, doc);
    notifyListeners();
  }

  Future<void> markNotificationAsRead(String id) async {
    await _apiClient.put(ApiEndpoints.markNotificationRead(id));
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx >= 0) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      notifyListeners();
    }
  }

  Future<void> markAllNotificationsAsRead() async {
    await _apiClient.put(ApiEndpoints.markAllNotificationsRead);
    for (int i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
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

  Future<void> recordPulmiAiProgressReport({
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
  }) async {
    final now = DateTime.now();
    if (!alreadySavedInBackend && _patientId.isNotEmpty) {
      final doctorConsultation = ConsultationModel(
        id: 'cst_pulmi_${now.millisecondsSinceEpoch}',
        patientId: _patientId,
        patientName: _profile.fullName.isNotEmpty ? _profile.fullName : 'Paciente',
        doctorId: 'usr_doc_001',
        doctorName: 'Equipo Médico MedDetect',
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
        physicalExamination:
            'Entrevista telemática estructurada por Pulmi IA (Disnea mMRC $mmrcGrade, Intensidad $intensityScore/10).',
        requiresXRay: perceivedEvolution == 'Peor',
        clinicalImpression: aiImpression,
        plan: aiPlanSuggestion,
        isConfirmedByDoctor: false,
      );
      await ConsultationRepository().saveConsultation(doctorConsultation);
    }

    if (_patientId.isNotEmpty) {
      PatientRepository.updatePatientActivity(
        _patientId,
        lastActivity: 'Nuevo Informe IA generado por Pulmi ($perceivedEvolution): ${extractedSymptoms.join(", ")}',
        trackingStatus: perceivedEvolution == 'Peor'
            ? 'Alerta reportada a Pulmi IA'
            : 'En seguimiento activo (Informe Pulmi IA)',
      );
      await syncFromBackend();
    }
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
