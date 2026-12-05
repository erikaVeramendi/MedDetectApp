class RouteNames {
  RouteNames._();

  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String patients = '/patients';
  static const String patientDetail = '/patients/:id';
  static const String registerPatient = '/patients/register';
  static const String consultations = '/consultations';
  static const String doctorAgenda = '/doctor/agenda';
  static const String liveConsultation = '/consultation/live';
  static const String newConsultation = '/consultation/new';
  static const String studies = '/studies';
  static const String aiAnalysis = '/ai-analysis';
  static const String laboratories = '/laboratories';
  static const String tracking = '/tracking';
  static const String alertsReports = '/alerts-reports';
  static const String settings = '/settings';

  // Admin Institutional Platform
  static const String adminDashboard = '/admin';
  static const String adminUsers = '/admin/users';
  static const String adminRoles = '/admin/roles';
  static const String adminInstitutions = '/admin/institutions';
  static const String adminStorage = '/admin/storage';
  static const String adminAiModels = '/admin/ai-models';
  static const String adminSystemHealth = '/admin/system-health';
  static const String adminIncidents = '/admin/incidents';
  static const String adminAudit = '/admin/audit';
  static const String adminSettings = '/admin/settings';
  static const String adminProfile = '/admin/profile';

  // Laboratory Platform
  static const String labDashboard = '/lab/dashboard';
  static const String labRequests = '/lab/requests';
  static const String labResults = '/lab/results';
  static const String labDocuments = '/lab/documents';
  static const String labValidation = '/lab/validation';
  static const String labTracking = '/lab/tracking';
  static const String labHistory = '/lab/history';
  static const String labIncidents = '/lab/incidents';
  static const String labSettings = '/lab/settings';

  // Patient Platform (Módulo Móvil del Paciente)
  static const String patientHome = '/patient/home';
  static const String patientAppointments = '/patient/appointments';
  static const String patientCenters = '/patient/centers';
  static const String patientProfile = '/patient/profile';
  static const String patientHealth = '/patient/health';
  static const String patientConsultations = '/patient/consultations';
  static const String patientStudies = '/patient/studies';
  static const String patientEvolution = '/patient/evolution';
  static const String patientDocuments = '/patient/documents';
  static const String patientNotifications = '/patient/notifications';
  static const String patientPrivacy = '/patient/privacy';
  static const String patientHelp = '/patient/help';
  static const String patientAvatar = '/patient/avatar';
}
