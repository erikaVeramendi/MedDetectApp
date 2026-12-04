import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_constants.dart';
import 'theme/app_theme.dart';
import 'router/app_router.dart';
import '../features/auth/presentation/auth_provider.dart';

import '../features/voice_dictation/presentation/doctor_voice_service.dart';

import '../features/laboratories/data/lab_order_repository.dart';
import '../features/institutional/data/admin_repository.dart';
import '../features/patient_portal/data/patient_portal_repository.dart';
import '../features/patient_portal/presentation/assistant/meddetect_assistant_provider.dart';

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

  @override
  void initState() {
    super.initState();
    _authProvider = AuthProvider();
    _voiceService = DoctorVoiceService();
    _labOrderRepo = LabOrderRepository();
    _adminRepo = AdminRepository();
    _patientPortalRepo = PatientPortalRepository();
    _assistantProvider = MedDetectAssistantProvider();
  }

  @override
  void dispose() {
    _voiceService.dispose();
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
      ],
      child: Builder(
        builder: (context) {
          final auth = context.watch<AuthProvider>();
          final router = createRouter(auth);

          return MaterialApp.router(
            title: '${AppConstants.appName} — Soporte Clínico IA',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.light,
            routerConfig: router,
          );
        },
      ),
    );
  }
}
