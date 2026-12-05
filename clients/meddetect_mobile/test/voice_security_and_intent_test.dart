import 'package:flutter_test/flutter_test.dart';
import 'package:meddetect_mobile/core/voice/global_voice_controller.dart';
import 'package:meddetect_mobile/core/voice/local_spanish_intent_engine.dart';
import 'package:meddetect_mobile/core/voice/voice_command_models.dart';
import 'package:meddetect_mobile/features/appointments/data/appointments_repository.dart';
import 'package:meddetect_mobile/features/auth/presentation/auth_provider.dart';
import 'package:meddetect_mobile/features/catalog/data/catalog_repository.dart';
import 'package:meddetect_mobile/features/patient_portal/data/patient_portal_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Control Transversal por Voz y Seguridad Clínica', () {
    late PatientPortalRepository portalRepo;
    late AppointmentsRepository appointmentsRepo;
    late CatalogRepository catalogRepo;

    setUp(() {
      portalRepo = PatientPortalRepository();
      appointmentsRepo = AppointmentsRepository();
      catalogRepo = CatalogRepository();
    });

    test('Seguridad: bloquea comandos por voz cuando no hay sesión autenticada', () async {
      final auth = AuthProvider();
      await auth.logout();
      final controller = GlobalVoiceController(
        authProvider: auth,
        portalRepo: portalRepo,
        appointmentsRepo: appointmentsRepo,
        catalogRepo: catalogRepo,
      );

      await controller.processSpokenInstruction('Quiero registrar mis síntomas');
      expect(controller.status, VoiceControlStatus.error);
      expect(controller.pendingConfirmation, isNull);
    });

    test('Seguridad Vital: detecta frases de emergencia respiratoria de inmediato', () {
      final res = LocalSpanishIntentEngine.tryFastLocalResolution(
        transcript: 'No puedo respirar y tengo dolor opresivo',
        role: 'patient',
        dialogState: const {},
      );
      expect(res, isNotNull);
      expect(res!['intent_type'], 'emergency');
      expect(res['requires_confirmation'], isFalse);
    });

    test('Paciente: flujo multi-turno de síntomas exige confirmación antes de guardar', () {
      // Turno 1: intención inicial
      final t1 = LocalSpanishIntentEngine.evaluateFallback(
        transcript: 'Quiero registrar mis síntomas',
        role: 'patient',
        patientId: 'pat_004',
        dialogState: const {},
        portalRepo: portalRepo,
        appointmentsRepo: appointmentsRepo,
        catalogRepo: catalogRepo,
      );
      expect(t1['intent_type'], 'slot_filling');
      expect(t1['requires_confirmation'], isFalse);

      // Turno 2: describe síntomas y duración
      final t2 = LocalSpanishIntentEngine.evaluateFallback(
        transcript: 'Tengo tos y dolor de garganta desde hace tres días',
        role: 'patient',
        patientId: 'pat_004',
        dialogState: t1['dialog_state'] as Map<String, dynamic>,
        portalRepo: portalRepo,
        appointmentsRepo: appointmentsRepo,
        catalogRepo: catalogRepo,
      );
      expect(t2['intent_type'], 'slot_filling');
      expect(t2['action'], 'ask_symptom_severity');

      // Turno 3: agrega intensidad -> genera propuesta con confirmación obligatoria
      final t3 = LocalSpanishIntentEngine.evaluateFallback(
        transcript: 'Sí, la tos es moderada',
        role: 'patient',
        patientId: 'pat_004',
        dialogState: t2['dialog_state'] as Map<String, dynamic>,
        portalRepo: portalRepo,
        appointmentsRepo: appointmentsRepo,
        catalogRepo: catalogRepo,
      );
      expect(t3['intent_type'], 'pending_confirmation');
      expect(t3['requires_confirmation'], isTrue);
      final draft = t3['draft_action'] as Map<String, dynamic>;
      expect(draft['operation'], 'create_symptom_log');
    });

    test('Médico: dictado de observación clínica requiere confirmación explícita', () {
      final t1 = LocalSpanishIntentEngine.evaluateFallback(
        transcript: 'Agrega una observación a la consulta',
        role: 'doctor',
        patientId: 'pat_001',
        activePatientId: 'pat_001',
        dialogState: const {},
        portalRepo: portalRepo,
        appointmentsRepo: appointmentsRepo,
        catalogRepo: catalogRepo,
      );
      expect(t1['intent_type'], 'slot_filling');

      final t2 = LocalSpanishIntentEngine.evaluateFallback(
        transcript: 'Paciente con mejoría ventilatoria, SatO2 95%, murmullo vesicular conservado.',
        role: 'doctor',
        patientId: 'pat_001',
        activePatientId: 'pat_001',
        dialogState: t1['dialog_state'] as Map<String, dynamic>,
        portalRepo: portalRepo,
        appointmentsRepo: appointmentsRepo,
        catalogRepo: catalogRepo,
      );
      expect(t2['intent_type'], 'pending_confirmation');
      expect(t2['requires_confirmation'], isTrue);
      final draft = t2['draft_action'] as Map<String, dynamic>;
      expect(draft['operation'], 'save_doctor_observation');
    });
  });
}
