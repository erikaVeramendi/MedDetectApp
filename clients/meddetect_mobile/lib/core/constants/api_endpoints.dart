import '../config/api_config.dart';

/// Endpoints del ecosistema compartido de microservicios de MedDetect.
/// Reutiliza el mismo Backend FastAPI (:8000), Visión IA (:8001), Voz/NLP (:8002)
/// y base de datos PostgreSQL (`meddetect_db`) que MedDetect Web.
class ApiEndpoints {
  ApiEndpoints._();

  static String get coreOrigin => ApiConfig.instance.coreOrigin;
  static String get aiOrigin => ApiConfig.instance.aiOrigin;
  static String get voiceOrigin => ApiConfig.instance.voiceOrigin;

  // URL Base para el Backend FastAPI (Core - PostgreSQL)
  static String get coreApiBaseUrl => '$coreOrigin/api/v1';

  // URL Base para el Servicio de IA (Visión y Grad-CAM)
  static String get aiServiceBaseUrl => '$aiOrigin/api/v1';

  // URL Base para el Servicio de Voz (Whisper + Clasificador CIE-10 + Ollama)
  static String get voiceServiceBaseUrl => '$voiceOrigin/api/v1';

  /// Convierte cualquier ruta relativa (`/media/...`, `/api/v1/...`) o URL local
  /// (`http://localhost:8000/...`) a la dirección alcanzable desde el dispositivo móvil.
  static String resolveMediaUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return '';
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://localhost:8000')) {
      return trimmed.replaceFirst('http://localhost:8000', coreOrigin);
    }
    if (trimmed.startsWith('http://127.0.0.1:8000')) {
      return trimmed.replaceFirst('http://127.0.0.1:8000', coreOrigin);
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return '$coreOrigin${trimmed.startsWith('/') ? '' : '/'}$trimmed';
  }

  // Auth & RBAC
  static String get login => '$coreApiBaseUrl/auth/token';
  static String get loginJson => '$coreApiBaseUrl/auth/login';
  static String get me => '$coreApiBaseUrl/auth/me';
  static String get refreshToken => '$coreApiBaseUrl/auth/refresh';

  // Pacientes
  static String get patients => '$coreApiBaseUrl/patients';
  static String patientDetail(String id) => '$coreApiBaseUrl/patients/$id';
  static String patientTimeline(String id) => '$coreApiBaseUrl/patients/$id/timeline';

  // Consultas
  static String get consultations => '$coreApiBaseUrl/consultations';
  static String consultationDetail(String id) => '$coreApiBaseUrl/consultations/$id';

  // Citas / Agenda Médica (Compartidas Paciente & Médico)
  static String get appointments => '$coreApiBaseUrl/appointments';
  static String appointmentDetail(String id) => '$coreApiBaseUrl/appointments/$id';

  // Notificaciones Persistentes
  static String get notifications => '$coreApiBaseUrl/notifications';
  static String markNotificationRead(String id) => '$coreApiBaseUrl/notifications/$id/read';
  static String get markAllNotificationsRead => '$coreApiBaseUrl/notifications/read-all';

  // Catálogos Móviles (Establecimientos de Salud & Educación Respiratoria)
  static String get healthCenters => '$coreApiBaseUrl/catalog/health-centers';
  static String get respiratoryEducation => '$coreApiBaseUrl/catalog/respiratory-education';

  // Órdenes de Laboratorio
  static String get labOrders => '$coreApiBaseUrl/lab-orders';
  static String labOrderDetail(String id) => '$coreApiBaseUrl/lab-orders/$id';
  static String get labIncidents => '$coreApiBaseUrl/lab-orders/incidents';
  static String resolveLabIncident(String id) => '$coreApiBaseUrl/lab-orders/incidents/$id/resolve';

  // Imágenes & Estudios
  static String get medicalStudies => '$coreApiBaseUrl/studies';
  static String get uploadStudy => '$coreApiBaseUrl/studies/upload';
  static String validateStudy(String studyId) => '$coreApiBaseUrl/studies/$studyId/validate';

  // IA & Grad-CAM
  static String get analyzeInference => '$aiServiceBaseUrl/inference/analyze';
  static String get runInference => '$aiServiceBaseUrl/inference/predict';
  static String gradCamHeatmap(String studyId) => '$aiServiceBaseUrl/inference/$studyId/gradcam';
  static String validateAiAnalysis(String analysisId) => '$coreApiBaseUrl/studies/$analysisId/validate';

  // Voz & NLP (Whisper + Ollama + Intenciones Multimodales)
  static String get transcribeVoice => '$voiceServiceBaseUrl/voice/transcribe';
  static String get structureClinicalNote => '$voiceServiceBaseUrl/voice/structure';
  static String get doctorVoiceAssistant => '$voiceServiceBaseUrl/voice/doctor-assistant';
  static String get pulmiVoiceAssistant => '$voiceServiceBaseUrl/voice/pulmi-assistant';
  static String get voiceCommandIntent => '$voiceServiceBaseUrl/voice/command-intent';

  // Métricas Institucionales & Auditoría
  static String get institutionalMetrics => '$coreApiBaseUrl/admin/metrics';
  static String get auditLogs => '$coreApiBaseUrl/admin/audit-logs';
  static String get usersManagement => '$coreApiBaseUrl/admin/users';

  // Portal del Paciente
  static String patientPortalSummary(String patientId) =>
      '$coreApiBaseUrl/portal/patient/$patientId/summary';
  static String patientPortalProfile(String patientId) =>
      '$coreApiBaseUrl/portal/patient/$patientId/profile';
  static String patientPortalSymptomLogs(String patientId) =>
      '$coreApiBaseUrl/portal/patient/$patientId/symptom-logs';
  static String patientPortalDocuments(String patientId) =>
      '$coreApiBaseUrl/portal/patient/$patientId/documents';
}
