/// Endpoints del ecosistema de microservicios de MedDetect
class ApiEndpoints {
  ApiEndpoints._();

  // URL Base para el Backend FastAPI (Core - PostgreSQL)
  static const String coreApiBaseUrl = 'http://localhost:8000/api/v1';

  // URL Base para el Servicio de IA (Visión y Grad-CAM)
  static const String aiServiceBaseUrl = 'http://localhost:8001/api/v1';

  // URL Base para el Servicio de Voz (Whisper + Ollama)
  static const String voiceServiceBaseUrl = 'http://localhost:8002/api/v1';

  // Auth & RBAC
  static const String login = '$coreApiBaseUrl/auth/token';
  static const String loginJson = '$coreApiBaseUrl/auth/login';
  static const String me = '$coreApiBaseUrl/auth/me';
  static const String refreshToken = '$coreApiBaseUrl/auth/refresh';

  // Pacientes
  static const String patients = '$coreApiBaseUrl/patients';
  static String patientDetail(String id) => '$coreApiBaseUrl/patients/$id';
  static String patientTimeline(String id) => '$coreApiBaseUrl/patients/$id/timeline';

  // Consultas
  static const String consultations = '$coreApiBaseUrl/consultations';
  static String consultationDetail(String id) => '$coreApiBaseUrl/consultations/$id';

  // Órdenes de Laboratorio
  static const String labOrders = '$coreApiBaseUrl/lab-orders';
  static String labOrderDetail(String id) => '$coreApiBaseUrl/lab-orders/$id';
  static const String labIncidents = '$coreApiBaseUrl/lab-orders/incidents';
  static String resolveLabIncident(String id) => '$coreApiBaseUrl/lab-orders/incidents/$id/resolve';

  // Imágenes & Estudios
  static const String medicalStudies = '$coreApiBaseUrl/studies';
  static const String uploadStudy = '$coreApiBaseUrl/studies/upload';

  // IA & Grad-CAM
  static const String runInference = '$aiServiceBaseUrl/inference/predict';
  static String gradCamHeatmap(String studyId) => '$aiServiceBaseUrl/inference/$studyId/gradcam';
  static String validateAiAnalysis(String analysisId) => '$coreApiBaseUrl/analysis/$analysisId/validate';

  // Voz & NLP (Whisper + Ollama)
  static const String transcribeVoice = '$voiceServiceBaseUrl/voice/transcribe';
  static const String structureClinicalNote = '$voiceServiceBaseUrl/voice/structure';
  static const String doctorVoiceAssistant = '$voiceServiceBaseUrl/voice/doctor-assistant';
  static const String pulmiVoiceAssistant = '$voiceServiceBaseUrl/voice/pulmi-assistant';

  // Métricas Institucionales & Auditoría
  static const String institutionalMetrics = '$coreApiBaseUrl/admin/metrics';
  static const String auditLogs = '$coreApiBaseUrl/admin/audit-logs';
  static const String usersManagement = '$coreApiBaseUrl/admin/users';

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
