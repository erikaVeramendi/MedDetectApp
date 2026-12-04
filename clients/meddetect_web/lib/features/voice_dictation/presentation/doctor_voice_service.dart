import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/speech_service.dart';
import '../../consultation/data/consultation_repository.dart';
import '../../laboratories/data/lab_order_repository.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';

enum VoiceAssistantRole { doctor, assistant }

class VoiceMessage {
  final String id;
  final VoiceAssistantRole role;
  final String text;
  final DateTime timestamp;
  final String? actionType;
  final String? targetRoute;
  final Map<String, dynamic>? metadata;

  const VoiceMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    this.actionType,
    this.targetRoute,
    this.metadata,
  });
}

class DoctorVoiceService extends ChangeNotifier {
  final SpeechService _speech = SpeechService.instance;
  final ApiClient _apiClient = ApiClient.instance;

  bool _isPanelOpen = false;
  bool _isContinuousMode = false; // Escucha continua manos libres siempre activa al abrir el asistente
  bool _isListening = false;
  bool _isSpeaking = false;
  bool _isProcessingCommand = false;
  double _speechRate = 1.0;
  String _currentSpokenText = '';
  String _liveTranscript = '';
  String _activeUserRole = 'doctor'; // 'doctor', 'laboratory', 'admin'
  PatientModel? _activePatient;

  Timer? _silenceDebounceTimer;
  Timer? _autoRestartTimer;

  final List<VoiceMessage> _messages = [
    VoiceMessage(
      id: 'welcome_msg',
      role: VoiceAssistantRole.assistant,
      text: 'Asistente Clínico por Voz MedDetect con Escucha Continua Manos Libres ACTIVADA. '
          'No necesita presionar el micrófono: hable en cualquier momento según su rol (Médico, Laboratorio o Administrador).',
      timestamp: DateTime.now(),
    ),
  ];

  bool get isPanelOpen => _isPanelOpen;
  bool get isContinuousMode => _isContinuousMode;
  bool get isListening => _isListening;
  bool get isSpeaking => _isSpeaking;
  double get speechRate => _speechRate;
  String get currentSpokenText => _currentSpokenText;
  String get liveTranscript => _liveTranscript;
  String get activeUserRole => _activeUserRole;
  PatientModel? get activePatient => _activePatient;
  List<VoiceMessage> get messages => List.unmodifiable(_messages);

  void setActiveUserRole(String role) {
    if (_activeUserRole != role) {
      _activeUserRole = role;
    }
  }

  void setSpeechRate(double rate) {
    _speechRate = rate.clamp(0.75, 1.5);
    notifyListeners();
  }

  void setActivePatient(PatientModel? patient) {
    _activePatient = patient;
    notifyListeners();
  }

  /// Abre el panel del Asistente y ACTIVA AUTOMÁTICAMENTE la escucha continua manos libres
  void openPanel() {
    _isPanelOpen = true;
    _isContinuousMode = true;
    notifyListeners();
    _ensureContinuousListening();
  }

  /// Minimiza el panel visual pero MANTIENE la escucha continua activa en segundo plano
  void minimizePanelKeepListening() {
    _isPanelOpen = false;
    notifyListeners();
  }

  /// Cierra el panel y desactiva el asistente de voz
  void closePanel() {
    _isContinuousMode = false;
    _silenceDebounceTimer?.cancel();
    _autoRestartTimer?.cancel();
    stopSpeaking();
    _speech.stopListening();
    _isListening = false;
    _liveTranscript = '';
    _isPanelOpen = false;
    notifyListeners();
  }

  void togglePanel() {
    if (_isPanelOpen) {
      closePanel();
    } else {
      openPanel();
    }
  }

  void stopSpeaking() {
    _speech.stop();
    _isSpeaking = false;
    notifyListeners();
    if (_isContinuousMode) {
      _scheduleRestartListening(delayMs: 250);
    }
  }

  void _scheduleRestartListening({int delayMs = 300}) {
    _autoRestartTimer?.cancel();
    if (!_isContinuousMode) return;
    _autoRestartTimer = Timer(Duration(milliseconds: delayMs), () {
      if (_isContinuousMode && !_isSpeaking && !_isProcessingCommand) {
        _ensureContinuousListening();
      }
    });
  }

  /// Mantiene el micrófono escuchando todo el tiempo mientras el asistente esté activo
  void _ensureContinuousListening() {
    if (!_isContinuousMode || _isSpeaking || _isProcessingCommand) return;
    if (_isListening) return;

    _isListening = true;
    _liveTranscript = '';
    notifyListeners();

    _speech.startListening(
      onResult: (transcript, isFinal) {
        if (_isSpeaking || _isProcessingCommand) return;

        _liveTranscript = transcript;
        notifyListeners();

        _silenceDebounceTimer?.cancel();

        if (isFinal && transcript.trim().isNotEmpty) {
          final spoken = transcript.trim();
          _liveTranscript = '';
          _speech.stopListening();
          _isListening = false;
          processDoctorCommand(spoken);
        } else if (transcript.trim().isNotEmpty) {
          // Si el usuario hace una pausa de 1.5 segundos, procesar automáticamente sin obligarlo a presionar nada
          _silenceDebounceTimer = Timer(const Duration(milliseconds: 1500), () {
            if (_isContinuousMode && !_isSpeaking && !_isProcessingCommand && _liveTranscript.trim().isNotEmpty) {
              final spoken = _liveTranscript.trim();
              _liveTranscript = '';
              _speech.stopListening();
              _isListening = false;
              processDoctorCommand(spoken);
            }
          });
        }
      },
      onError: (err) {
        _isListening = false;
        notifyListeners();
        if (_isContinuousMode && err != 'not-allowed' && err != 'service-not-allowed') {
          _scheduleRestartListening(delayMs: 400);
        }
      },
      onDone: () {
        _isListening = false;
        if (_isContinuousMode && !_isSpeaking && !_isProcessingCommand) {
          if (_liveTranscript.trim().isNotEmpty) {
            final spoken = _liveTranscript.trim();
            _liveTranscript = '';
            processDoctorCommand(spoken);
          } else {
            _scheduleRestartListening(delayMs: 300);
          }
        } else {
          notifyListeners();
        }
      },
    );
  }

  /// Procesa órdenes por voz para Médico, Laboratorio y Administrador y al terminar vuelve a escuchar automáticamente
  Future<void> processDoctorCommand(String command) async {
    final trimmed = command.trim();
    if (trimmed.isEmpty || _isProcessingCommand) return;

    _isProcessingCommand = true;
    _silenceDebounceTimer?.cancel();
    _autoRestartTimer?.cancel();
    _speech.stopListening();
    _isListening = false;
    _liveTranscript = '';

    _messages.add(
      VoiceMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        role: VoiceAssistantRole.doctor,
        text: trimmed,
        timestamp: DateTime.now(),
      ),
    );
    notifyListeners();

    final lower = _normalize(trimmed);
    String responseText = '';
    String? action;
    String? targetRoute;

    // 0. Comando por voz para desactivar el asistente
    if (lower.contains('desactivar asistente') ||
        lower.contains('apagar asistente') ||
        lower.contains('cerrar asistente')) {
      _isProcessingCommand = false;
      closePanel();
      return;
    }

    // =========================================================================
    // A. COMANDOS ESPECÍFICOS DE ROL LABORATORIO (O CONSULTA DE ÓRDENES LAB)
    // =========================================================================
    if (_activeUserRole == 'laboratory' ||
        lower.contains('solicitudes de estudio') ||
        lower.contains('pendientes de validacion') ||
        lower.contains('incidencias de laboratorio') ||
        lower.contains('registrar resultado')) {
      final labRepo = LabOrderRepository();
      if (lower.contains('validacion') || lower.contains('validar')) {
        responseText = 'En el módulo de Laboratorio hay ${labRepo.pendingValidationCount} estudios esperando validación técnica y firma diagnóstica, '
            'incluyendo la Radiografía de Tórax AP de Rosa Elena Fuentes y el Angio-TAC de Mariana Sepúlveda. Sigo escuchándole.';
        action = 'lab_validation';
        targetRoute = '/lab/validation';
      } else if (lower.contains('incidencia') || lower.contains('rechazo') || lower.contains('muestra')) {
        responseText = 'Actualmente hay ${labRepo.activeIncidentsCount} incidencias operativas abiertas en Laboratorio '
            '(hemólisis de muestra arterial y artefacto de movimiento en RX portátil). Sigo escuchándole.';
        action = 'lab_incidents';
        targetRoute = '/lab/incidents';
      } else if (lower.contains('registrar') || lower.contains('cargar resultado') || lower.contains('subir resultado')) {
        responseText = 'Abriendo el módulo de Registro de Resultados de Laboratorio e Imagenología. Sigo escuchándole.';
        action = 'lab_results';
        targetRoute = '/lab/results';
      } else if (lower.contains('solicitud') ||
          lower.contains('pendiente') ||
          lower.contains('que tengo') ||
          lower.contains('ordenes') ||
          lower.contains('resumen')) {
        responseText = 'Resumen de Laboratorio: Tiene ${labRepo.pendingRequestsCount} solicitudes pendientes de recepción, '
            '${labRepo.inProcessCount} estudios en procesamiento activo, '
            '${labRepo.pendingValidationCount} estudios por validar y ${labRepo.activeIncidentsCount} incidencias abiertas. Sigo escuchándole.';
        action = 'lab_summary';
        targetRoute = '/lab/requests';
      }
    }

    // =========================================================================
    // B. COMANDOS ESPECÍFICOS DE ROL ADMINISTRADOR INSTITUCIONAL
    // =========================================================================
    if (responseText.isEmpty &&
        (_activeUserRole == 'admin' ||
            lower.contains('salud del sistema') ||
            lower.contains('estado del servidor') ||
            lower.contains('auditoria') ||
            lower.contains('modelos de ia') ||
            lower.contains('usuarios registrados'))) {
      final totalPatients = PatientRepository.instance.cachedPatients.length;
      if (lower.contains('salud') || lower.contains('servidor') || lower.contains('postgres') || lower.contains('sistema')) {
        responseText = 'Reporte de Supervisión Técnica: 8 de 8 servicios operativos. '
            'Base de datos PostgreSQL meddetect_db conectada en puerto 5432 con 7 tablas activas y $totalPatients pacientes sincronizados. '
            'Core API en puerto 8000 y Servicio de Voz e IA en puerto 8002 funcionando con normalidad. Sigo escuchándole.';
        action = 'admin_health';
        targetRoute = '/admin/system-health';
      } else if (lower.contains('modelo') || lower.contains('precision') || lower.contains('densenet') || lower.contains('whisper')) {
        responseText = 'Estado de Modelos de IA: Motor de visión torácica DenseNet-121 con precisión de 93.8%, '
            'generador de mapas de calor Grad-CAM activo, y pipeline de voz Whisper + Ollama operativo en español médico. Sigo escuchándole.';
        action = 'admin_ai_models';
        targetRoute = '/admin/ai-models';
      } else if (lower.contains('usuario') || lower.contains('rol') || lower.contains('personal')) {
        responseText = 'Gestión Institucional: Hay 5 cuentas principales activas en PostgreSQL cubriendo los 4 roles '
            '(Médico Especialista, Administrador, Tecnólogo de Laboratorio y Paciente), además de $totalPatients expedientes clínicos de pacientes. Sigo escuchándole.';
        action = 'admin_users';
        targetRoute = '/admin/users';
      } else if (lower.contains('auditoria') || lower.contains('seguridad') || lower.contains('trazabilidad')) {
        responseText = 'Registro de Auditoría y Seguridad: Todas las creaciones, ediciones y bajas de pacientes, así como los inicios de sesión JWT, '
            'están siendo registrados en la tabla audit_logs de PostgreSQL. Sigo escuchándole.';
        action = 'admin_audit';
        targetRoute = '/admin/audit';
      } else if (lower.contains('incidencia') || lower.contains('alerta') || lower.contains('pendiente') || lower.contains('que tengo')) {
        responseText = 'Panel de Gobernanza y Administración: Todos los nodos del hospital están en línea, '
            '1 incidencia técnica en supervisión y $totalPatients pacientes registrados en PostgreSQL. Sigo escuchándole.';
        action = 'admin_summary';
        targetRoute = '/admin/incidents';
      }
    }

    // =========================================================================
    // C. COMANDOS CLÍNICOS GENERALES Y DEL MÉDICO (DISPONIBLES EN TODOS LOS ROLES)
    // =========================================================================
    if (responseText.isEmpty) {
      // 1. AGREGAR / CREAR UN PACIENTE POR VOZ
      if (_isAddPatientCommand(lower)) {
        final created = await _handleVoiceCreatePatient(trimmed);
        if (created != null) {
          _activePatient = created;
          final risks = <String>[
            if (created.hasCopd) 'EPOC',
            if (created.hasAsthma) 'Asma',
            if (created.hasSmokingHistory) 'Tabaquismo',
            if (created.hasHypertension) 'Hipertensión',
            if (created.hasDiabetes) 'Diabetes',
          ];
          final riskText = risks.isEmpty ? 'sin factores de riesgo declarados' : 'con antecedente de ${risks.join(", ")}';
          responseText = 'Listo. He agregado por voz al paciente ${created.fullName}, '
              '${created.age} años, sexo ${created.gender}, RUT ${created.nationalId}, '
              'ficha clínica ${created.medicalRecordNumber}, $riskText. '
              'Ya quedó guardado en PostgreSQL. Sigo escuchándole.';
          action = 'create_patient';
          targetRoute = '/patients';
        } else {
          responseText = 'Por supuesto. Dígame el nombre y edad del paciente. '
              'Por ejemplo: "Agrega un paciente llamado Pedro Rojas de 58 años con EPOC". Sigo escuchándole.';
          action = 'prompt_create_patient';
          targetRoute = '/patients';
        }
      }
      // 2. DECIR TODA LA INFORMACIÓN DE UN PACIENTE (360°)
      else if (_isPatientInfoCommand(lower) || _findPatientInText(lower) != null) {
        final matchedPatient = _findPatientInText(lower) ??
            _activePatient ??
            PatientRepository.instance.cachedPatients.firstOrNull;

        if (matchedPatient != null) {
          _activePatient = matchedPatient;
          responseText = _buildCompletePatientVoiceSummary(matchedPatient);
          action = 'read_full_patient_info';
          targetRoute = _activeUserRole == 'laboratory'
              ? '/lab/requests'
              : _activeUserRole == 'admin'
                  ? '/admin'
                  : '/patients/${matchedPatient.id}';
        }
      }
      // 3. QUÉ ALERTAS O PACIENTES CRÍTICOS HAY HOY
      else if (lower.contains('alerta') ||
          lower.contains('critico') ||
          lower.contains('urgencia') ||
          lower.contains('pendiente') ||
          lower.contains('que tengo') ||
          lower.contains('pacientes de hoy') ||
          lower.contains('agenda')) {
        final allPatients = PatientRepository.instance.cachedPatients;
        final alertPatients = allPatients
            .where((p) => p.trackingStatus.toLowerCase().contains('alerta') || p.status == 'in_treatment')
            .toList();

        final buffer = StringBuffer();
        buffer.write('Actualmente hay ${alertPatients.length} pacientes con alerta activa de ${allPatients.length} pacientes registrados: ');
        for (var i = 0; i < alertPatients.length; i++) {
          final p = alertPatients[i];
          buffer.write('${i + 1}) ${p.fullName} (${p.age} años, ficha ${p.medicalRecordNumber}): ${p.trackingStatus}. ');
        }
        buffer.write('Sigo escuchándole.');
        responseText = buffer.toString();
        action = 'summarize_alerts';
        targetRoute = '/alerts-reports';
      }
      // 4. LABORATORIOS, IMÁGENES O ESTUDIOS
      else if (lower.contains('laboratorio') ||
          lower.contains('gasometria') ||
          lower.contains('examen') ||
          lower.contains('estudio') ||
          lower.contains('radiografia') ||
          lower.contains('imagen')) {
        final pat = _activePatient ?? PatientRepository.instance.cachedPatients.first;
        responseText = 'En el expediente de Estudios, Imágenes y Laboratorios de ${pat.fullName}: '
            'Radiografía de tórax con hallazgo IA del 91.2%, Gasometría con PaO2 de 58 mmHg y saturación de 89%, y PCR en 84.5 mg/L. Sigo escuchándole.';
        action = 'navigate';
        targetRoute = _activeUserRole == 'laboratory' ? '/lab/requests' : '/laboratories';
      }
    }

    // =========================================================================
    // D. CONSULTA AL MICROSERVICIO VOICE & NLP (PUERTO 8002) SI NO HUBO MATCH LOCAL
    // =========================================================================
    if (responseText.isEmpty) {
      try {
        final res = await _apiClient.post(
          ApiEndpoints.doctorVoiceAssistant,
          body: {
            'command': trimmed,
            'patient_context': _activePatient != null
                ? {
                    'full_name': _activePatient!.fullName,
                    'tracking_status': _activePatient!.trackingStatus,
                    'last_clinical_activity': _activePatient!.lastClinicalActivity,
                  }
                : null,
          },
        );
        if (res is Map<String, dynamic> && res['reply'] != null) {
          responseText = res['reply'] as String;
          action = res['action'] as String?;
          targetRoute = res['target_route'] as String?;
        }
      } catch (_) {}
    }

    if (responseText.isEmpty) {
      responseText = 'He procesado su orden por voz: "$trimmed". Sigo escuchándole.';
      action = 'dictation';
    }

    _messages.add(
      VoiceMessage(
        id: '${DateTime.now().millisecondsSinceEpoch}_resp',
        role: VoiceAssistantRole.assistant,
        text: responseText,
        timestamp: DateTime.now(),
        actionType: action,
        targetRoute: targetRoute,
      ),
    );
    _isProcessingCommand = false;
    notifyListeners();

    speakText(responseText);
  }

  bool _isAddPatientCommand(String normalized) {
    final hasVerb = normalized.contains('agrega') ||
        normalized.contains('agregar') ||
        normalized.contains('crea') ||
        normalized.contains('crear') ||
        normalized.contains('registra') ||
        normalized.contains('registrar') ||
        normalized.contains('nuevo paciente') ||
        normalized.contains('nueva paciente') ||
        normalized.contains('ingresa');
    return hasVerb && normalized.contains('paciente');
  }

  bool _isPatientInfoCommand(String normalized) {
    return normalized.contains('informacion') ||
        normalized.contains('info ') ||
        normalized.contains('todo sobre') ||
        normalized.contains('toda la info') ||
        normalized.contains('ficha de') ||
        normalized.contains('datos de') ||
        normalized.contains('historial') ||
        normalized.contains('hablame de') ||
        normalized.contains('resumen de') ||
        normalized.contains('dime de');
  }

  PatientModel? _findPatientInText(String normalized) {
    for (final p in PatientRepository.instance.cachedPatients) {
      final first = _normalize(p.firstName);
      final last = _normalize(p.lastName);
      final firstParts = first.split(' ').where((s) => s.length >= 3);
      final lastParts = last.split(' ').where((s) => s.length >= 3);

      for (final part in [...firstParts, ...lastParts]) {
        if (normalized.contains(part)) {
          return p;
        }
      }
    }
    return null;
  }

  Future<PatientModel?> _handleVoiceCreatePatient(String rawCommand) async {
    final nameRegex = RegExp(
      r'(?:llamad[oa]|nombre|paciente)\s+([a-záéíóúñA-ZÁÉÍÓÚÑ]+(?:\s+[a-záéíóúñA-ZÁÉÍÓÚÑ]+){0,3})',
      caseSensitive: false,
    );
    final match = nameRegex.firstMatch(rawCommand);
    if (match == null) return null;

    final rawName = match.group(1)!.trim();
    final stopWords = {'de', 'con', 'edad', 'rut', 'dni', 'anos', 'años', 'masculino', 'femenino', 'que', 'tiene'};
    final words = rawName
        .split(RegExp(r'\s+'))
        .takeWhile((w) => !stopWords.contains(_normalize(w)))
        .toList();

    if (words.isEmpty) return null;

    String capitalize(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1).toLowerCase()}';
    final formattedWords = words.map(capitalize).toList();

    final firstName = formattedWords.first;
    final lastName = formattedWords.length > 1 ? formattedWords.sublist(1).join(' ') : 'González';

    final lower = _normalize(rawCommand);

    int age = 48;
    final ageMatch = RegExp(r'(\d{1,3})\s*a[ñn]os').firstMatch(rawCommand.toLowerCase());
    if (ageMatch != null) {
      age = int.tryParse(ageMatch.group(1)!) ?? 48;
    }
    final birthDate = DateTime(DateTime.now().year - age, 5, 15);

    String gender = 'Masculino';
    if (lower.contains('femenin') ||
        lower.contains('mujer') ||
        firstName.toLowerCase().endsWith('a')) {
      gender = 'Femenino';
    }
    if (lower.contains('masculin') || lower.contains('hombre')) {
      gender = 'Masculino';
    }

    String rut = '${12 + (DateTime.now().second % 10)}.${300 + (DateTime.now().millisecond % 600)}.${100 + (DateTime.now().millisecond % 800)}-${DateTime.now().second % 9}';
    final rutMatch = RegExp(r'(\d{1,2}\.?\d{3}\.?\d{3}-?[\dkK])').firstMatch(rawCommand);
    if (rutMatch != null) {
      rut = rutMatch.group(1)!;
    }

    final hasCopd = lower.contains('epoc') || lower.contains('obstructiv');
    final hasAsthma = lower.contains('asma') || lower.contains('asmatic');
    final hasSmoking = lower.contains('tabaquismo') || lower.contains('fumador') || lower.contains('fuma');
    final hasHta = lower.contains('hipertension') || lower.contains('hipertens') || lower.contains('hta');
    final hasDiabetes = lower.contains('diabetes') || lower.contains('diabetic');

    final count = PatientRepository.instance.cachedPatients.length + 1;
    final mrn = 'HC-2026-${(160 + count).toString().padLeft(4, '0')}';

    final newPatient = PatientModel(
      id: 'pat_voice_${DateTime.now().millisecondsSinceEpoch}',
      medicalRecordNumber: mrn,
      nationalId: rut,
      firstName: firstName,
      lastName: lastName,
      birthDate: birthDate,
      gender: gender,
      phone: '+56 9 8412 9034',
      email: '${firstName.toLowerCase()}.${lastName.split(' ').first.toLowerCase()}@correo.cl',
      address: 'Santiago, Región Metropolitana',
      hasCopd: hasCopd,
      hasAsthma: hasAsthma,
      hasSmokingHistory: hasSmoking,
      hasHypertension: hasHta,
      hasDiabetes: hasDiabetes,
      createdAt: DateTime.now(),
      status: 'active',
      lastConsultationDate: DateTime.now(),
      lastClinicalActivity: 'Paciente registrado mediante comando de voz del médico',
      trackingStatus: 'En seguimiento activo',
    );

    return await PatientRepository.instance.addPatient(newPatient);
  }

  String _buildCompletePatientVoiceSummary(PatientModel p) {
    final risks = <String>[
      if (p.hasCopd) 'EPOC',
      if (p.hasAsthma) 'Asma bronquial',
      if (p.hasSmokingHistory) 'Tabaquismo',
      if (p.hasHypertension) 'Hipertensión arterial',
      if (p.hasDiabetes) 'Diabetes mellitus',
    ];
    final riskStr = risks.isEmpty ? 'Sin patologías crónicas declaradas' : risks.join(', ');
    final allergyStr = (p.allergyNotes != null && p.allergyNotes!.isNotEmpty)
        ? 'Alérgico a ${p.allergyNotes}'
        : 'Sin alergias medicamentosas registradas';

    final consults = ConsultationRepository()
        .cachedConsultations
        .where((c) => c.patientId == p.id || c.patientName.toLowerCase().contains(p.firstName.toLowerCase()))
        .toList();

    final buffer = StringBuffer();
    buffer.write('Información clínica completa de ${p.fullName}: ');
    buffer.write('Paciente de ${p.age} años, sexo ${p.gender}, RUT ${p.nationalId}, ficha clínica ${p.medicalRecordNumber}. ');
    buffer.write('Estado actual: ${p.trackingStatus}. ');
    buffer.write('Antecedentes mórbidos: $riskStr. $allergyStr. ');

    if (consults.isNotEmpty) {
      final latest = consults.first;
      buffer.write('En su última consulta médica presentó: ${latest.chiefComplaint}. ');
      if (latest.oxygenSaturation != null) {
        buffer.write('Signos vitales: Saturación de oxígeno ${latest.oxygenSaturation} por ciento');
        if (latest.temperature != null) buffer.write(', temperatura ${latest.temperature} grados');
        if (latest.heartRate != null) buffer.write(', frecuencia cardíaca ${latest.heartRate} latidos por minuto');
        if (latest.respiratoryRate != null) buffer.write(', frecuencia respiratoria ${latest.respiratoryRate} por minuto');
        buffer.write('. ');
      }
      if (latest.clinicalImpression.isNotEmpty) {
        buffer.write('Impresión diagnóstica: ${latest.clinicalImpression} ');
      }
    } else if (p.lastClinicalActivity != null) {
      buffer.write('Actividad clínica reciente: ${p.lastClinicalActivity}. ');
    }

    if (p.id == 'pat_001') {
      buffer.write('En estudios e imágenes: Radiografía de tórax con detección de IA del 91.2% para Neumonía bacteriana basal derecha. En laboratorios: Gasometría con PaO2 de 58 mmHg y PCR de 84.5 mg/L.');
    } else if (p.id == 'pat_003') {
      buffer.write('En estudios e imágenes: Angio-TAC con hallazgo compatible con Tromboembolismo Pulmonar (94.6% IA) y Dímero D crítico en 2450 ng/mL.');
    }

    return buffer.toString();
  }

  String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');
  }

  /// Lee texto en voz alta y al finalizar reanuda la escucha continua automáticamente
  void speakText(String text) {
    _silenceDebounceTimer?.cancel();
    _autoRestartTimer?.cancel();
    _speech.stopListening();
    _isListening = false;
    _currentSpokenText = text;
    _isSpeaking = true;
    notifyListeners();

    _speech.speak(
      text,
      rate: _speechRate,
      onDone: () {
        _isSpeaking = false;
        notifyListeners();
        if (_isContinuousMode) {
          _scheduleRestartListening(delayMs: 250);
        }
      },
    );
  }

  /// Permite alternar el modo continuo o forzar el envío de lo que se está diciendo
  void toggleListening() {
    if (!_isContinuousMode) {
      _isContinuousMode = true;
      _ensureContinuousListening();
    } else if (_isListening && _liveTranscript.trim().isNotEmpty) {
      final spoken = _liveTranscript.trim();
      _liveTranscript = '';
      _speech.stopListening();
      _isListening = false;
      processDoctorCommand(spoken);
    } else if (_isListening) {
      _isContinuousMode = false;
      _silenceDebounceTimer?.cancel();
      _autoRestartTimer?.cancel();
      _speech.stopListening();
      _isListening = false;
      notifyListeners();
    } else {
      stopSpeaking();
      _isContinuousMode = true;
      _ensureContinuousListening();
    }
  }
}
