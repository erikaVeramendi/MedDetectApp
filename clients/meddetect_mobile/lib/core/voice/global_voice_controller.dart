import 'dart:async';
import 'package:flutter/material.dart';
import '../../features/appointments/data/appointments_repository.dart';
import '../../features/auth/presentation/auth_provider.dart';
import '../../features/catalog/data/catalog_repository.dart';
import '../../features/consultation/data/consultation_repository.dart';
import '../../features/consultation/domain/consultation_model.dart';
import '../../features/patient_portal/data/patient_portal_repository.dart';
import '../constants/api_endpoints.dart';
import '../network/api_client.dart';
import '../services/speech_service.dart';
import 'local_spanish_intent_engine.dart';
import 'voice_command_models.dart';

/// Controlador Transversal de Voz de MedDetect Flutter.
/// Habilita navegación, consultas, llenado conversacional de formularios y ejecución
/// controlada de acciones para los perfiles de Paciente y Médico en toda la aplicación.
class GlobalVoiceController extends ChangeNotifier {
  final SpeechService _speech = SpeechService.instance;
  final ApiClient _api = ApiClient.instance;

  AuthProvider authProvider;
  PatientPortalRepository portalRepo;
  AppointmentsRepository appointmentsRepo;
  CatalogRepository catalogRepo;

  void Function(String route)? _routerNavigate;
  bool Function()? _routerCanPop;
  VoidCallback? _routerPop;
  String _currentRoute = '/';

  VoiceControlStatus _status = VoiceControlStatus.idle;
  bool _isSheetExpanded = false;
  bool _voiceReplyEnabled = true;
  double _speechRate = 1.0;

  String _liveTranscript = '';
  String _lastRecognizedCommand = '';
  String _lastSpokenReply = '';
  String? _errorMessage;
  String? _activeDoctorPatientId;

  Map<String, dynamic> _dialogState = {};
  PendingVoiceConfirmation? _pendingConfirmation;
  final List<VoiceTurnRecord> _history = [];
  final List<String> _routeStack = [];

  Timer? _silenceCommitTimer;

  GlobalVoiceController({
    required this.authProvider,
    required this.portalRepo,
    required this.appointmentsRepo,
    required this.catalogRepo,
  });

  void updateDependencies({
    required AuthProvider authProvider,
    required PatientPortalRepository portalRepo,
    required AppointmentsRepository appointmentsRepo,
    required CatalogRepository catalogRepo,
  }) {
    this.authProvider = authProvider;
    this.portalRepo = portalRepo;
    this.appointmentsRepo = appointmentsRepo;
    this.catalogRepo = catalogRepo;
  }

  void bindRouter({
    required void Function(String route) onNavigate,
    required bool Function() canPop,
    required VoidCallback onPop,
  }) {
    _routerNavigate = onNavigate;
    _routerCanPop = canPop;
    _routerPop = onPop;
  }

  void registerCurrentRoute(String route) {
    if (route.isEmpty || route == _currentRoute) return;
    if (_currentRoute.isNotEmpty && _currentRoute != '/login') {
      if (_routeStack.isEmpty || _routeStack.last != _currentRoute) {
        _routeStack.add(_currentRoute);
        if (_routeStack.length > 20) {
          _routeStack.removeAt(0);
        }
      }
    }
    _currentRoute = route;
  }

  void setActiveDoctorPatientId(String? patientId) {
    _activeDoctorPatientId = patientId;
  }

  // Getters públicos
  VoiceControlStatus get status => _status;
  bool get isSheetExpanded => _isSheetExpanded;
  bool get voiceReplyEnabled => _voiceReplyEnabled;
  double get speechRate => _speechRate;
  String get liveTranscript => _liveTranscript;
  String get lastRecognizedCommand => _lastRecognizedCommand;
  String get lastSpokenReply => _lastSpokenReply;
  String? get errorMessage => _errorMessage;
  PendingVoiceConfirmation? get pendingConfirmation => _pendingConfirmation;
  List<VoiceTurnRecord> get history => List.unmodifiable(_history);
  bool get hasActiveMultiTurnFlow => _dialogState['active_flow'] != null;
  String? get activeDoctorPatientId => _activeDoctorPatientId;

  void toggleSheetExpanded([bool? open]) {
    _isSheetExpanded = open ?? !_isSheetExpanded;
    notifyListeners();
  }

  void setVoiceReplyEnabled(bool enabled) {
    _voiceReplyEnabled = enabled;
    if (!enabled && _speech.isSpeaking) {
      _speech.stop();
      if (_status == VoiceControlStatus.speaking) {
        _status = _pendingConfirmation != null
            ? VoiceControlStatus.awaitingConfirmation
            : VoiceControlStatus.idle;
      }
    }
    notifyListeners();
  }

  void setSpeechRate(double rate) {
    _speechRate = rate.clamp(0.75, 1.35);
    notifyListeners();
  }

  /// Verifica sesión autenticada y consentimiento de privacidad antes de activar el micrófono.
  bool _verifySecurityAndConsent() {
    if (!authProvider.isAuthenticated || authProvider.currentUser == null) {
      _status = VoiceControlStatus.error;
      _errorMessage = 'Debes iniciar sesión con tus credenciales antes de utilizar comandos por voz.';
      _isSheetExpanded = true;
      notifyListeners();
      return false;
    }

    if (authProvider.currentUser!.isPatient) {
      final voiceConsent = portalRepo.consents.where((c) => c.id == 'cns_03').firstOrNull;
      if (voiceConsent != null && !voiceConsent.isActive) {
        _status = VoiceControlStatus.error;
        _errorMessage =
            'El consentimiento de uso de voz está desactivado en Privacidad y seguridad. Actívalo para usar el micrófono o utiliza los controles táctiles.';
        _isSheetExpanded = true;
        notifyListeners();
        return false;
      }
    }
    return true;
  }

  /// Botón principal accesible: inicia o detiene explícitamente la captura de voz.
  void toggleMicrophoneCapture() {
    if (_status == VoiceControlStatus.listening) {
      stopCaptureAndProcessIfAny();
      return;
    }
    if (_status == VoiceControlStatus.speaking || _speech.isSpeaking) {
      stopSpeaking();
    }
    startListeningExplicitly();
  }

  void startListeningExplicitly() {
    if (!_verifySecurityAndConsent()) return;

    _silenceCommitTimer?.cancel();
    _speech.stop();
    _errorMessage = null;
    _liveTranscript = '';
    _isSheetExpanded = true;
    _status = VoiceControlStatus.listening;
    notifyListeners();

    _speech.startListening(
      forceRestart: true,
      onResult: (transcript, isFinal) {
        _liveTranscript = transcript;
        notifyListeners();

        _silenceCommitTimer?.cancel();
        if (isFinal && transcript.trim().isNotEmpty) {
          final captured = transcript.trim();
          _liveTranscript = '';
          _speech.stopListening();
          processSpokenInstruction(captured);
        } else if (transcript.trim().isNotEmpty) {
          _silenceCommitTimer = Timer(const Duration(milliseconds: 1700), () {
            if (_status == VoiceControlStatus.listening && _liveTranscript.trim().isNotEmpty) {
              final captured = _liveTranscript.trim();
              _liveTranscript = '';
              _speech.stopListening();
              processSpokenInstruction(captured);
            }
          });
        }
      },
      onError: (err) {
        _silenceCommitTimer?.cancel();
        _status = VoiceControlStatus.error;
        _errorMessage = 'No se pudo reconocer el audio ($err). Puedes intentar de nuevo o escribir tu instrucción abajo.';
        notifyListeners();
      },
      onDone: () {
        if (_status == VoiceControlStatus.listening) {
          if (_liveTranscript.trim().isNotEmpty) {
            final captured = _liveTranscript.trim();
            _liveTranscript = '';
            processSpokenInstruction(captured);
          } else {
            _status = _pendingConfirmation != null
                ? VoiceControlStatus.awaitingConfirmation
                : VoiceControlStatus.idle;
            notifyListeners();
          }
        }
      },
    );
  }

  /// Detiene inmediatamente la captura de voz.
  void stopCapture({bool discard = false}) {
    _silenceCommitTimer?.cancel();
    _speech.stopListening();
    if (discard) {
      _liveTranscript = '';
    }
    _status = _pendingConfirmation != null
        ? VoiceControlStatus.awaitingConfirmation
        : VoiceControlStatus.idle;
    notifyListeners();
  }

  void stopCaptureAndProcessIfAny() {
    _silenceCommitTimer?.cancel();
    final pendingText = _liveTranscript.trim();
    _liveTranscript = '';
    _speech.stopListening();
    if (pendingText.isNotEmpty) {
      processSpokenInstruction(pendingText);
    } else {
      _status = _pendingConfirmation != null
          ? VoiceControlStatus.awaitingConfirmation
          : VoiceControlStatus.idle;
      notifyListeners();
    }
  }

  void stopSpeaking() {
    _speech.stop();
    if (_status == VoiceControlStatus.speaking) {
      _status = _pendingConfirmation != null
          ? VoiceControlStatus.awaitingConfirmation
          : VoiceControlStatus.idle;
      notifyListeners();
    }
  }

  /// Repite en voz alta la última respuesta emitida por el sistema.
  void repeatLastReply() {
    if (_lastSpokenReply.trim().isEmpty) return;
    _speakFeedback(_lastSpokenReply, autoListenAfter: false);
  }

  /// Procesa una instrucción (hablada o corregida manualmente por texto).
  Future<void> processSpokenInstruction(String rawText) async {
    if (!_verifySecurityAndConsent()) return;
    final clean = rawText.trim();
    if (clean.isEmpty) return;

    _silenceCommitTimer?.cancel();
    _speech.stopListening();
    _speech.stop();

    _errorMessage = null;
    _lastRecognizedCommand = clean;
    _status = VoiceControlStatus.processing;
    _isSheetExpanded = true;
    _history.add(
      VoiceTurnRecord(
        id: 'usr_${DateTime.now().millisecondsSinceEpoch}',
        isUser: true,
        text: clean,
        timestamp: DateTime.now(),
      ),
    );
    notifyListeners();

    final user = authProvider.currentUser!;
    final role = user.role;
    final patientId = user.effectivePatientId;

    // Si hay una confirmación sensible en espera y el usuario dice "confirmar" o "cancelar"
    if (_pendingConfirmation != null) {
      final norm = LocalSpanishIntentEngine.normalize(clean);
      if (['confirmar', 'confirmo', 'si', 'si confirmo', 'guardar', 'de acuerdo'].contains(norm)) {
        await confirmPendingAction();
        return;
      }
      if (['cancelar', 'cancela', 'no', 'anular', 'no guardar'].contains(norm)) {
        cancelPendingAction();
        return;
      }
    }

    // 1. Intento de resolución local instantánea (navegación directa, emergencias, retroceso)
    Map<String, dynamic>? result = LocalSpanishIntentEngine.tryFastLocalResolution(
      transcript: clean,
      role: role,
      dialogState: _dialogState,
    );

    // 2. Orquestador NLP en Backend (:8002/api/v1/voice/command-intent) con contexto real y JWT
    if (result == null) {
      try {
        final backendRes = await _api.post(
          ApiEndpoints.voiceCommandIntent,
          body: {
            'transcript': clean,
            'role': role,
            'current_route': _currentRoute,
            'patient_id': patientId,
            'active_patient_id': _activeDoctorPatientId,
            'dialog_state': _dialogState,
          },
        );
        if (backendRes is Map<String, dynamic>) {
          result = backendRes;
        }
      } catch (_) {
        // 3. Respaldo local completo en español si el microservicio de voz no está corriendo
        result = LocalSpanishIntentEngine.evaluateFallback(
          transcript: clean,
          role: role,
          patientId: patientId,
          activePatientId: _activeDoctorPatientId,
          dialogState: _dialogState,
          portalRepo: portalRepo,
          appointmentsRepo: appointmentsRepo,
          catalogRepo: catalogRepo,
        );
      }
    }

    result ??= LocalSpanishIntentEngine.evaluateFallback(
      transcript: clean,
      role: role,
      patientId: patientId,
      activePatientId: _activeDoctorPatientId,
      dialogState: _dialogState,
      portalRepo: portalRepo,
      appointmentsRepo: appointmentsRepo,
      catalogRepo: catalogRepo,
    );

    await _applyIntentResult(result);
  }

  Future<void> _applyIntentResult(Map<String, dynamic> res) async {
    final intentType = res['intent_type']?.toString() ?? 'query';
    final action = res['action']?.toString() ?? '';
    final targetRoute = res['target_route']?.toString();
    final spokenReply = res['spoken_reply']?.toString() ?? 'Instrucción procesada.';
    final requiresConf = res['requires_confirmation'] == true;

    if (res['active_patient_id'] != null) {
      _activeDoctorPatientId = res['active_patient_id'].toString();
    }

    _dialogState = res['dialog_state'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(res['dialog_state'] as Map<String, dynamic>)
        : {};

    // Control de diálogo: cancelar
    if (intentType == 'dialog_control' && action == 'cancel') {
      _pendingConfirmation = null;
      _dialogState = {};
      _recordSystemTurn(spokenReply);
      _speakFeedback(spokenReply, autoListenAfter: false);
      return;
    }

    // Navegación hacia atrás ("Volver a la pantalla anterior")
    if (action == 'go_back') {
      if (_routerCanPop?.call() == true) {
        _routerPop?.call();
      } else if (_routeStack.isNotEmpty) {
        final prev = _routeStack.removeLast();
        _routerNavigate?.call(prev);
      } else {
        final fallbackHome = (authProvider.currentUser?.isPatient ?? false) ? '/patient/home' : '/dashboard';
        _routerNavigate?.call(fallbackHome);
      }
      _recordSystemTurn(spokenReply);
      _speakFeedback(spokenReply, autoListenAfter: false);
      return;
    }

    // Navegar a la pantalla objetivo si aplica
    if (targetRoute != null && targetRoute.isNotEmpty && targetRoute != _currentRoute) {
      _routerNavigate?.call(targetRoute);
    }

    // Si requiere confirmación explícita (Operación clínica o administrativa sensible)
    if (requiresConf && res['draft_action'] is Map<String, dynamic>) {
      _pendingConfirmation = PendingVoiceConfirmation.fromDraftJson(
        res['draft_action'] as Map<String, dynamic>,
        targetRoute: targetRoute,
      );
      _isSheetExpanded = true;
      _recordSystemTurn(spokenReply, targetRoute: targetRoute);
      _speakFeedback(spokenReply, autoListenAfter: true, stayInConfirmation: true);
      return;
    }

    final isEmergency = intentType == 'emergency';
    final shouldFollowUpListen = intentType == 'slot_filling';
    _recordSystemTurn(spokenReply, targetRoute: targetRoute, isEmergency: isEmergency);
    _speakFeedback(spokenReply, autoListenAfter: shouldFollowUpListen);
  }

  /// Actualiza el campo editable de la tarjeta de confirmación antes de guardar.
  void updatePendingEditableValue(String updatedValue) {
    final curr = _pendingConfirmation;
    if (curr == null) return;
    final newPayload = Map<String, dynamic>.from(curr.payload);
    newPayload[curr.editableFieldKey] = updatedValue.trim();
    if (curr.editableFieldKey == 'notes') {
      newPayload['observations'] = updatedValue.trim();
    }
    final newSummary = Map<String, String>.from(curr.summaryFields);
    newSummary['Detalle / Observación'] = updatedValue.trim();
    _pendingConfirmation = PendingVoiceConfirmation(
      operation: curr.operation,
      title: curr.title,
      summaryFields: newSummary,
      payload: newPayload,
      patientId: curr.patientId,
      targetRoute: curr.targetRoute,
      editableFieldKey: curr.editableFieldKey,
      initialEditableValue: updatedValue,
    );
    notifyListeners();
  }

  /// Ejecuta la acción sensible ÚNICAMENTE tras la confirmación explícita del usuario autenticado.
  Future<void> confirmPendingAction() async {
    final pending = _pendingConfirmation;
    if (pending == null || !_verifySecurityAndConsent()) return;

    _speech.stopListening();
    _speech.stop();
    _status = VoiceControlStatus.processing;
    notifyListeners();

    final user = authProvider.currentUser!;
    String confirmationMessage = 'La información ha sido guardada correctamente en el sistema MedDetect.';

    try {
      switch (pending.operation) {
        case 'create_symptom_log':
          final pid = pending.patientId ?? user.effectivePatientId;
          portalRepo.setActivePatientId(pid);
          final payload = pending.payload;
          final syms = (payload['symptoms'] as List? ?? ['Registro por voz']).map((e) => e.toString()).toList();
          portalRepo.updateDraft(
            symptoms: syms,
            mmrcGrade: (payload['dyspnea_mmrc'] as num?)?.toInt() ?? 1,
            intensityScore: (payload['intensity_score'] as num?)?.toInt() ?? 4,
            perceivedEvolution: payload['perceived_evolution']?.toString() ?? 'Estable',
            observations: payload['notes']?.toString() ?? '',
          );
          portalRepo.submitCurrentDraft();
          await portalRepo.syncFromBackend();
          confirmationMessage = 'Perfecto. Tus síntomas quedaron registrados y sincronizados con el panel de tu médico.';
          break;

        case 'create_appointment':
          final pid = pending.patientId ?? user.effectivePatientId;
          final payload = pending.payload;
          final dt = DateTime.tryParse(payload['scheduled_at']?.toString() ?? '') ??
              DateTime.now().add(const Duration(days: 3));
          await appointmentsRepo.createAppointment(
            patientId: pid,
            patientName: user.isPatient ? user.fullName : null,
            scheduledAt: dt,
            reason: payload['reason']?.toString() ?? 'Control respiratorio',
            modality: payload['modality']?.toString() ?? 'Presencial',
            channel: 'mobile_voice_confirmed',
          );
          confirmationMessage = 'Listo. Tu solicitud de cita fue registrada exitosamente.';
          break;

        case 'mark_notifications_read':
          portalRepo.markAllNotificationsAsRead();
          try {
            await _api.put(ApiEndpoints.markAllNotificationsRead);
          } catch (_) {}
          confirmationMessage = 'Todas tus notificaciones fueron marcadas como leídas.';
          break;

        case 'save_doctor_observation':
          if (!user.isDoctor && !user.isAdmin) {
            throw Exception('Solo el perfil médico está autorizado para guardar observaciones clínicas.');
          }
          final p = pending.payload;
          final pid = pending.patientId ?? p['patient_id']?.toString() ?? 'pat_001';
          final newCons = ConsultationModel(
            id: 'cst_voice_${DateTime.now().millisecondsSinceEpoch}',
            patientId: pid,
            patientName: p['patient_name']?.toString() ?? 'Paciente en Seguimiento',
            doctorId: user.id,
            doctorName: user.fullName,
            dateTime: DateTime.now(),
            status: ConsultationStatus.finalized,
            chiefComplaint: p['chief_complaint']?.toString() ?? 'Observación clínica por voz',
            symptoms: const [
              RespiratorySymptom(code: 'SYMP_OBS', name: 'Observación evolutiva', severity: 'moderate', daysOfEvolution: 1),
            ],
            clinicalHistoryNotes: p['clinical_history_notes']?.toString() ?? '',
            temperature: (p['temperature'] as num?)?.toDouble(),
            oxygenSaturation: (p['oxygen_saturation'] as num?)?.toInt(),
            heartRate: (p['heart_rate'] as num?)?.toInt(),
            respiratoryRate: (p['respiratory_rate'] as num?)?.toInt(),
            physicalExamination: p['physical_exam']?.toString() ?? 'Murmullo vesicular conservado.',
            requiresXRay: p['requires_xray'] == true,
            clinicalImpression: p['clinical_impression']?.toString() ?? 'Control clínico respiratorio',
            plan: p['treatment_plan']?.toString() ?? 'Continuar seguimiento clínico',
            isConfirmedByDoctor: true,
            finalizedAt: DateTime.now(),
          );
          ConsultationRepository().saveConsultation(newCons);
          confirmationMessage = 'Observación clínica confirmada y guardada en PostgreSQL.';
          break;

        default:
          confirmationMessage = 'Acción confirmada y registrada.';
      }

      _pendingConfirmation = null;
      _dialogState = {};
      _recordSystemTurn(confirmationMessage, targetRoute: pending.targetRoute);
      _speakFeedback(confirmationMessage, autoListenAfter: false);
    } catch (e) {
      _status = VoiceControlStatus.error;
      _errorMessage = 'Error al ejecutar la operación autorizada: $e';
      notifyListeners();
    }
  }

  void cancelPendingAction() {
    _pendingConfirmation = null;
    _dialogState = {};
    const msg = 'Operación cancelada. No se realizó ningún cambio en tus registros.';
    _recordSystemTurn(msg);
    _speakFeedback(msg, autoListenAfter: false);
  }

  void _recordSystemTurn(String text, {String? targetRoute, bool isEmergency = false}) {
    _lastSpokenReply = text;
    _history.add(
      VoiceTurnRecord(
        id: 'sys_${DateTime.now().millisecondsSinceEpoch}',
        isUser: false,
        text: text,
        timestamp: DateTime.now(),
        targetRoute: targetRoute,
        isEmergency: isEmergency,
      ),
    );
  }

  void _speakFeedback(
    String text, {
    required bool autoListenAfter,
    bool stayInConfirmation = false,
  }) {
    if (!_voiceReplyEnabled) {
      _status = stayInConfirmation
          ? VoiceControlStatus.awaitingConfirmation
          : VoiceControlStatus.idle;
      notifyListeners();
      return;
    }

    _status = VoiceControlStatus.speaking;
    notifyListeners();

    final isPatient = authProvider.currentUser?.isPatient ?? false;
    void onSpeechCompleted() {
      if (stayInConfirmation && _pendingConfirmation != null) {
        _status = VoiceControlStatus.awaitingConfirmation;
        notifyListeners();
        return;
      }
      if (autoListenAfter) {
        Future.delayed(const Duration(milliseconds: 280), () {
          startListeningExplicitly();
        });
      } else {
        _status = VoiceControlStatus.idle;
        notifyListeners();
      }
    }

    if (isPatient) {
      _speech.speakAvatar(text, rate: _speechRate, onDone: onSpeechCompleted);
    } else {
      _speech.speak(text, rate: _speechRate, onDone: onSpeechCompleted);
    }
  }
}
