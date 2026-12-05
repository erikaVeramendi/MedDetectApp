import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/auth_provider.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/dashboard/presentation/clinical_dashboard_screen.dart';
import '../../features/patients/presentation/patient_list_screen.dart';
import '../../features/patients/presentation/patient_detail_screen.dart';
import '../../features/patients/presentation/register_patient_screen.dart';
import '../../features/consultation/domain/consultation_model.dart';
import '../../features/consultation/presentation/consultation_list_screen.dart';
import '../../features/consultation/presentation/doctor_agenda_screen.dart';
import '../../features/consultation/presentation/live_consultation_screen.dart';
import '../../features/consultation/presentation/new_consultation_screen.dart';
import '../../features/medical_images/presentation/image_upload_screen.dart';
import '../../features/ai_analysis/presentation/ai_analysis_screen.dart';
import '../../features/laboratories/presentation/laboratories_screen.dart';
import '../../features/longitudinal_tracking/presentation/split_comparison_screen.dart';
import '../../features/alerts_reports/presentation/alerts_reports_screen.dart';
import '../../features/settings/presentation/doctor_settings_screen.dart';
import '../../features/institutional/presentation/admin_dashboard_screen.dart';
import '../../features/institutional/presentation/audit_log_screen.dart';
import '../../features/institutional/presentation/user_management_screen.dart';
import '../../features/institutional/presentation/admin_roles_screen.dart';
import '../../features/institutional/presentation/admin_institutions_screen.dart';
import '../../features/institutional/presentation/admin_storage_screen.dart';
import '../../features/institutional/presentation/admin_ai_models_screen.dart';
import '../../features/institutional/presentation/admin_system_health_screen.dart';
import '../../features/institutional/presentation/admin_incidents_screen.dart';
import '../../features/institutional/presentation/admin_settings_screen.dart';
import '../../features/institutional/presentation/admin_profile_screen.dart';
import '../../features/laboratories/presentation/lab_dashboard_screen.dart';
import '../../features/laboratories/presentation/lab_requests_screen.dart';
import '../../features/laboratories/presentation/lab_results_entry_screen.dart';
import '../../features/laboratories/presentation/lab_documents_screen.dart';
import '../../features/laboratories/presentation/lab_validation_screen.dart';
import '../../features/laboratories/presentation/lab_tracking_screen.dart';
import '../../features/laboratories/presentation/lab_history_screen.dart';
import '../../features/laboratories/presentation/lab_incidents_screen.dart';
import '../../features/laboratories/presentation/lab_settings_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_home_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_appointments_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_centers_education_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_profile_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_health_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_consultations_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_studies_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_evolution_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_documents_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_notifications_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_privacy_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_help_screen.dart';
import '../../features/patient_portal/presentation/screens/patient_avatar_screen.dart';
import 'route_names.dart';

GoRouter createRouter(AuthProvider authProvider) {
  return GoRouter(
    initialLocation: RouteNames.dashboard,
    refreshListenable: authProvider,
    redirect: (BuildContext context, GoRouterState state) {
      final isAuthenticated = authProvider.isAuthenticated;
      final isLoggingIn = state.uri.path == RouteNames.login;

      if (!isAuthenticated && !isLoggingIn) {
        return RouteNames.login;
      }
      if (isAuthenticated && isLoggingIn) {
        if (authProvider.currentUser?.isPatient ?? false) {
          return RouteNames.patientHome;
        }
        if (authProvider.currentUser?.isAdmin ?? false) {
          return RouteNames.adminDashboard;
        }
        if (authProvider.currentUser?.isLaboratory ?? false) {
          return RouteNames.labDashboard;
        }
        return RouteNames.dashboard;
      }

      // Role Based Access Guard
      final isPatient = authProvider.currentUser?.isPatient ?? false;
      final isPatientRoute = state.uri.path == '/patient' || state.uri.path.startsWith('/patient/');

      if (isPatient && !isPatientRoute && !isLoggingIn) {
        return RouteNames.patientHome;
      }
      if (!isPatient && isPatientRoute) {
        return RouteNames.dashboard;
      }

      final isAdminRoute = state.uri.path == '/admin' || state.uri.path.startsWith('/admin/');
      if (isAdminRoute && !(authProvider.currentUser?.isAdmin ?? false)) {
        return RouteNames.dashboard;
      }
      final isLabRoute = state.uri.path == '/lab' || state.uri.path.startsWith('/lab/');
      if (isLabRoute && !(authProvider.currentUser?.isLaboratory ?? false)) {
        return RouteNames.dashboard;
      }
      if (state.uri.path == RouteNames.dashboard && (authProvider.currentUser?.isLaboratory ?? false)) {
        return RouteNames.labDashboard;
      }
      if (state.uri.path == RouteNames.dashboard && (authProvider.currentUser?.isAdmin ?? false)) {
        return RouteNames.adminDashboard;
      }
      if (state.uri.path == RouteNames.dashboard && isPatient) {
        return RouteNames.patientHome;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RouteNames.dashboard,
        builder: (context, state) => const ClinicalDashboardScreen(),
      ),
      GoRoute(
        path: RouteNames.patients,
        builder: (context, state) => const PatientListScreen(),
        routes: [
          GoRoute(
            path: 'register',
            builder: (context, state) => const RegisterPatientScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) {
              final id = state.pathParameters['id'] ?? 'pat_001';
              return PatientDetailScreen(patientId: id);
            },
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.consultations,
        builder: (context, state) => const ConsultationListScreen(),
      ),
      GoRoute(
        path: RouteNames.doctorAgenda,
        builder: (context, state) => const DoctorAgendaScreen(),
      ),
      GoRoute(
        path: RouteNames.liveConsultation,
        builder: (context, state) => const LiveConsultationScreen(),
      ),
      GoRoute(
        path: RouteNames.newConsultation,
        builder: (context, state) {
          final extra = state.extra;
          return NewConsultationScreen(
            initialConsultation: extra is ConsultationModel ? extra : null,
          );
        },
      ),
      GoRoute(
        path: RouteNames.studies,
        builder: (context, state) => const ImageUploadScreen(),
      ),
      GoRoute(
        path: RouteNames.aiAnalysis,
        builder: (context, state) => const AiAnalysisScreen(),
      ),
      GoRoute(
        path: RouteNames.laboratories,
        builder: (context, state) => const LaboratoriesScreen(),
      ),
      GoRoute(
        path: RouteNames.tracking,
        builder: (context, state) => const SplitComparisonScreen(),
      ),
      GoRoute(
        path: RouteNames.alertsReports,
        builder: (context, state) => const AlertsReportsScreen(),
      ),
      GoRoute(
        path: RouteNames.settings,
        builder: (context, state) => const DoctorSettingsScreen(),
      ),

      // Admin Institutional Platform Routes
      GoRoute(
        path: RouteNames.adminDashboard,
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: RouteNames.adminUsers,
        builder: (context, state) => const UserManagementScreen(),
      ),
      GoRoute(
        path: RouteNames.adminRoles,
        builder: (context, state) => const AdminRolesScreen(),
      ),
      GoRoute(
        path: RouteNames.adminInstitutions,
        builder: (context, state) => const AdminInstitutionsScreen(),
      ),
      GoRoute(
        path: RouteNames.adminStorage,
        builder: (context, state) => const AdminStorageScreen(),
      ),
      GoRoute(
        path: RouteNames.adminAiModels,
        builder: (context, state) => const AdminAiModelsScreen(),
      ),
      GoRoute(
        path: RouteNames.adminSystemHealth,
        builder: (context, state) => const AdminSystemHealthScreen(),
      ),
      GoRoute(
        path: RouteNames.adminIncidents,
        builder: (context, state) => const AdminIncidentsScreen(),
      ),
      GoRoute(
        path: RouteNames.adminAudit,
        builder: (context, state) => const AuditLogScreen(),
      ),
      GoRoute(
        path: RouteNames.adminSettings,
        builder: (context, state) => const AdminSettingsScreen(),
      ),
      GoRoute(
        path: RouteNames.adminProfile,
        builder: (context, state) => const AdminProfileScreen(),
      ),

      // Laboratory Platform Routes
      GoRoute(
        path: RouteNames.labDashboard,
        builder: (context, state) => const LabDashboardScreen(),
      ),
      GoRoute(
        path: RouteNames.labRequests,
        builder: (context, state) => const LabRequestsScreen(),
      ),
      GoRoute(
        path: RouteNames.labResults,
        builder: (context, state) => const LabResultsEntryScreen(),
      ),
      GoRoute(
        path: RouteNames.labDocuments,
        builder: (context, state) => const LabDocumentsScreen(),
      ),
      GoRoute(
        path: RouteNames.labValidation,
        builder: (context, state) => const LabValidationScreen(),
      ),
      GoRoute(
        path: RouteNames.labTracking,
        builder: (context, state) => const LabTrackingScreen(),
      ),
      GoRoute(
        path: RouteNames.labHistory,
        builder: (context, state) => const LabHistoryScreen(),
      ),
      GoRoute(
        path: RouteNames.labIncidents,
        builder: (context, state) => const LabIncidentsScreen(),
      ),
      GoRoute(
        path: RouteNames.labSettings,
        builder: (context, state) => const LabSettingsScreen(),
      ),

      // Patient Platform (Módulo del Paciente) Routes
      GoRoute(
        path: RouteNames.patientHome,
        builder: (context, state) => const PatientHomeScreen(),
      ),
      GoRoute(
        path: RouteNames.patientAppointments,
        builder: (context, state) => const PatientAppointmentsScreen(),
      ),
      GoRoute(
        path: RouteNames.patientCenters,
        builder: (context, state) => const PatientCentersEducationScreen(),
      ),
      GoRoute(
        path: RouteNames.patientProfile,
        builder: (context, state) => const PatientProfileScreen(),
      ),
      GoRoute(
        path: RouteNames.patientHealth,
        builder: (context, state) => const PatientHealthScreen(),
      ),
      GoRoute(
        path: RouteNames.patientConsultations,
        builder: (context, state) => const PatientConsultationsScreen(),
      ),
      GoRoute(
        path: RouteNames.patientStudies,
        builder: (context, state) => const PatientStudiesScreen(),
      ),
      GoRoute(
        path: RouteNames.patientEvolution,
        builder: (context, state) => const PatientEvolutionScreen(),
      ),
      GoRoute(
        path: RouteNames.patientDocuments,
        builder: (context, state) => const PatientDocumentsScreen(),
      ),
      GoRoute(
        path: RouteNames.patientNotifications,
        builder: (context, state) => const PatientNotificationsScreen(),
      ),
      GoRoute(
        path: RouteNames.patientPrivacy,
        builder: (context, state) => const PatientPrivacyScreen(),
      ),
      GoRoute(
        path: RouteNames.patientHelp,
        builder: (context, state) => const PatientHelpScreen(),
      ),
      GoRoute(
        path: RouteNames.patientAvatar,
        builder: (context, state) => const PatientAvatarScreen(),
      ),
    ],
  );
}
