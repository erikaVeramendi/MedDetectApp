import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_constants.dart';
import '../core/voice/global_voice_controller.dart';
import '../features/appointments/data/appointments_repository.dart';
import '../features/auth/presentation/auth_provider.dart';
import '../features/catalog/data/catalog_repository.dart';
import '../features/institutional/data/admin_repository.dart';
import '../features/laboratories/data/lab_order_repository.dart';
import '../features/patient_portal/data/patient_portal_repository.dart';
import '../features/patient_portal/presentation/assistant/meddetect_assistant_provider.dart';
import '../features/voice_dictation/presentation/doctor_voice_service.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class MedDetectWebApp extends StatefulWidget {
  const MedDetectWebApp({super.key});

  @override
  State<MedDetectWebApp> createState() => _MedDetectWebAppState();
}

class _MedDetectWebAppState extends State<MedDetectWebApp> {
  late final AuthProvider _authProvider;
  late final DoctorVoiceService _voiceService;
  late final LabOrderRepository _labOrderRepo;
  late final AdminRepository _adminRepo;
  late final PatientPortalRepository _patientPortalRepo;
  late final MedDetectAssistantProvider _assistantProvider;
  late final AppointmentsRepository _appointmentsRepo;
  late final CatalogRepository _catalogRepo;
  late final GlobalVoiceController _globalVoiceController;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    initializeDateFormatting('es');
    _authProvider = AuthProvider();
    _voiceService = DoctorVoiceService();
    _labOrderRepo = LabOrderRepository();
    _adminRepo = AdminRepository();
    _patientPortalRepo = PatientPortalRepository();
    _assistantProvider = MedDetectAssistantProvider();
    _appointmentsRepo = AppointmentsRepository();
    _catalogRepo = CatalogRepository();
    _globalVoiceController = GlobalVoiceController(
      authProvider: _authProvider,
      portalRepo: _patientPortalRepo,
      appointmentsRepo: _appointmentsRepo,
      catalogRepo: _catalogRepo,
    );
    _router = createRouter(_authProvider);
  }

  @override
  void dispose() {
    _voiceService.dispose();
    _globalVoiceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        ChangeNotifierProvider<DoctorVoiceService>.value(value: _voiceService),
        ChangeNotifierProvider<LabOrderRepository>.value(value: _labOrderRepo),
        ChangeNotifierProvider<AdminRepository>.value(value: _adminRepo),
        ChangeNotifierProvider<PatientPortalRepository>.value(value: _patientPortalRepo),
        ChangeNotifierProvider<MedDetectAssistantProvider>.value(value: _assistantProvider),
        ChangeNotifierProvider<AppointmentsRepository>.value(value: _appointmentsRepo),
        ChangeNotifierProvider<CatalogRepository>.value(value: _catalogRepo),
        ChangeNotifierProvider<GlobalVoiceController>.value(value: _globalVoiceController),
      ],
      child: MaterialApp.router(
        title: '${AppConstants.appName} Móvil — Asistencia Clínica Multimodal',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.light,
        routerConfig: _router,
      ),
    );
  }
}
