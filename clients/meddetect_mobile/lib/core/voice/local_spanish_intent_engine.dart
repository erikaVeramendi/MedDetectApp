import '../../features/appointments/data/appointments_repository.dart';
import '../../features/catalog/data/catalog_repository.dart';
import '../../features/patient_portal/data/patient_portal_repository.dart';
import '../../features/patients/data/patient_repository.dart';
import '../../features/voice_dictation/domain/voice_models.dart';

/// Intérprete local ultrarrápido de comandos naturales en español.
/// Resuelve sin latencia comandos de navegación, control de diálogo y respaldo local
/// cuando el microservicio NLP (:8002) no está disponible, manteniendo siempre la
/// compuerta obligatoria de confirmación para toda operación sensible.
class LocalSpanishIntentEngine {
  static const Map<String, int> _wordNumbers = {
    'un': 1,
    'uno': 1,
    'una': 1,
    'dos': 2,
    'tres': 3,
    'cuatro': 4,
    'cinco': 5,
    'seis': 6,
    'siete': 7,
    'ocho': 8,
    'nueve': 9,
    'diez': 10,
    'quince': 15,
    'treinta': 30,
  };

  static String normalize(String input) {
    return input
        .toLowerCase()
        .trim()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');
  }

  /// Comandos instantáneos de navegación o control de diálogo que no requieren viaje de red.
  static Map<String, dynamic>? tryFastLocalResolution({
    required String transcript,
    required String role,
    required Map<String, dynamic> dialogState,
  }) {
    final norm = normalize(transcript);
    if (norm.isEmpty) return null;

    // 1. Emergencias respiratorias (Prioridad absoluta de seguridad clínica)
    const emergencyTriggers = [
      'no puedo respirar',
      'me ahogo',
      'asfixia',
      'labios morados',
      'labios azules',
      'dolor opresivo',
      'tos con sangre',
      'escupo sangre',
      'desmayo',
    ];
    if (emergencyTriggers.any(norm.contains)) {
      return {
        'intent_type': 'emergency',
        'action': 'emergency_alert',
        'spoken_reply':
            'Atención médica urgente. Los síntomas que mencionas pueden requerir atención presencial inmediata. '
            'Por favor acude al servicio de urgencias más cercano o llama al 131 ahora mismo.',
        'requires_confirmation': false,
        'dialog_state': <String, dynamic>{},
      };
    }

    // 2. Controles universales de confirmación / cancelación / retroceso
    if (norm == 'cancelar' || norm == 'cancela' || norm == 'anular' || norm == 'no guardar' || norm.contains('cancelar operacion')) {
      return {
        'intent_type': 'dialog_control',
        'action': 'cancel',
        'spoken_reply': 'Operación cancelada. No se guardó ningún cambio.',
        'requires_confirmation': false,
        'dialog_state': <String, dynamic>{},
      };
    }

    if (norm == 'confirmar' || norm == 'confirmo' || norm == 'si confirmo' || norm == 'si guardar') {
      return {
        'intent_type': 'dialog_control',
        'action': 'confirm',
        'spoken_reply': 'Confirmación recibida.',
        'requires_confirmation': false,
        'dialog_state': <String, dynamic>{},
      };
    }

    // Si hay un flujo multi-turno activo, dejar que el motor completo (servidor o fallback completo) lo procese
    if (dialogState['active_flow'] != null) {
      return null;
    }

    if (norm.contains('volver atras') ||
        norm.contains('pantalla anterior') ||
        norm == 'volver' ||
        norm == 'regresar' ||
        norm == 'ir atras') {
      return {
        'intent_type': 'navigation',
        'action': 'go_back',
        'spoken_reply': 'Volviendo a la pantalla anterior.',
        'requires_confirmation': false,
        'dialog_state': <String, dynamic>{},
      };
    }

    final isNav = norm.startsWith('ir a') ||
        norm.startsWith('abrir') ||
        norm.startsWith('abre') ||
        norm.startsWith('mostrar') ||
        norm.startsWith('muestrame') ||
        norm.startsWith('ver ') ||
        norm.startsWith('llevame a');

    if (role == 'patient') {
      if (norm == 'ir al inicio' || norm == 'inicio' || norm == 'abrir inicio') {
        return _nav('/patient/home', 'Abriendo la pantalla de inicio.');
      }
      if (isNav && (norm.contains('perfil') || norm.contains('mis datos'))) {
        return _nav('/patient/profile', 'Abriendo tu perfil personal.');
      }
      if (isNav && (norm.contains('historial') || norm.contains('mi salud'))) {
        return _nav('/patient/health', 'Abriendo tu historial médico autorizado.');
      }
      if (isNav && norm.contains('documento')) {
        return _nav('/patient/documents', 'Abriendo tus documentos médicos.');
      }
      if (isNav && (norm.contains('privacidad') || norm.contains('consentimiento'))) {
        return _nav('/patient/privacy', 'Abriendo privacidad y consentimientos.');
      }
      if (norm == 'ir a mis citas' || norm == 'abrir mis citas' || norm == 'ver mis citas') {
        return _nav('/patient/appointments', 'Abriendo tus citas médicas.');
      }
      if (norm.contains('centro de salud') || norm.contains('centros de salud') || norm.contains('establecimiento')) {
        return _nav('/patient/centers', 'Mostrando establecimientos de salud y guía respiratoria.');
      }
    } else {
      if (norm == 'ir al inicio' || norm == 'inicio' || norm.contains('panel clinico')) {
        return _nav('/dashboard', 'Abriendo el panel clínico principal.');
      }
      if (norm == 'ir a mis pacientes' || norm == 'abrir pacientes' || norm == 'lista de pacientes' || norm == 'ver pacientes') {
        return _nav('/patients', 'Mostrando la lista de pacientes.');
      }
      if (norm == 'abrir la agenda' || norm == 'abrir agenda' || norm == 'ver agenda' || norm == 'ir a la agenda') {
        return _nav('/doctor/agenda', 'Abriendo tu agenda médica.');
      }
      if (isNav && (norm.contains('radiografia') || norm.contains('analisis ia') || norm.contains('grad cam'))) {
        return _nav('/ai-analysis', 'Abriendo el análisis radiológico con IA.');
      }
      if (isNav && norm.contains('comparador')) {
        return _nav('/tracking', 'Abriendo el comparador evolutivo longitudinal.');
      }
    }

    return null;
  }

  static Map<String, dynamic> _nav(String route, String spoken) {
    return {
      'intent_type': 'navigation',
      'action': 'navigate',
      'target_route': route,
      'spoken_reply': spoken,
      'requires_confirmation': false,
      'dialog_state': <String, dynamic>{},
    };
  }

  /// Motor local completo de respaldo cuando `:8002` no responde en red local.
  static Map<String, dynamic> evaluateFallback({
    required String transcript,
    required String role,
    required String patientId,
    String? activePatientId,
    required Map<String, dynamic> dialogState,
    required PatientPortalRepository portalRepo,
    required AppointmentsRepository appointmentsRepo,
    required CatalogRepository catalogRepo,
  }) {
    final norm = normalize(transcript);
    final activeFlow = dialogState['active_flow']?.toString();
    final slots = Map<String, dynamic>.from(dialogState['collected_slots'] as Map? ?? {});

    if (activeFlow == 'symptom_registration') {
      return _localSymptomFlow(transcript, norm, slots, patientId);
    }
    if (activeFlow == 'appointment_request') {
      return _localAppointmentFlow(transcript, norm, slots, patientId);
    }
    if (activeFlow == 'doctor_observation') {
      return _localDoctorObservationFlow(transcript, slots, activePatientId);
    }
    if (activeFlow == 'patient_lookup_confirm') {
      if (['si', 'claro', 'abrir', 'abrir ficha', 'adelante'].contains(norm)) {
        final pid = slots['matched_patient_id']?.toString() ?? 'pat_001';
        final pname = slots['matched_patient_name']?.toString() ?? 'el paciente';
        return {
          'intent_type': 'navigation',
          'action': 'open_patient_detail',
          'target_route': '/patients/$pid',
          'active_patient_id': pid,
          'spoken_reply': 'Abriendo la ficha de $pname. Tienes acceso a su historial clínico y últimos síntomas. ¿Qué deseas consultar?',
          'requires_confirmation': false,
          'dialog_state': <String, dynamic>{},
        };
      }
    }

    if (role == 'patient') {
      if (norm.contains('marcar') && norm.contains('notificacion')) {
        return {
          'intent_type': 'pending_confirmation',
          'action': 'mark_notifications_read',
          'target_route': '/patient/notifications',
          'spoken_reply': 'Voy a marcar tus notificaciones pendientes como leídas. ¿Confirmas?',
          'requires_confirmation': true,
          'dialog_state': <String, dynamic>{},
          'draft_action': {
            'operation': 'mark_notifications_read',
            'title': 'Marcar Notificaciones como Leídas',
            'summary_fields': {'Acción': 'Marcar avisos pendientes como leídos'},
            'payload': <String, dynamic>{},
          },
        };
      }
      if (norm.contains('solicitar') && norm.contains('cita') || norm.contains('pedir una cita') || norm.contains('quiero una cita')) {
        return _localAppointmentFlow(transcript, norm, {}, patientId);
      }
      if (norm.contains('cita')) {
        final next = appointmentsRepo.nextAppointmentForPatient(patientId);
        final reply = next != null
            ? 'Tu próxima cita es el ${next.scheduledAt.day}/${next.scheduledAt.month}/${next.scheduledAt.year} con ${next.doctorName} por: ${next.reason}.'
            : 'No tienes citas próximas agendadas. Puedes decir: Quiero solicitar una cita.';
        return {
          'intent_type': 'query',
          'action': 'query_appointments',
          'target_route': '/patient/appointments',
          'spoken_reply': reply,
          'requires_confirmation': false,
          'dialog_state': <String, dynamic>{},
        };
      }
      if (norm.contains('notificacion') || norm.contains('aviso')) {
        final unread = portalRepo.unreadNotificationsCount;
        final reply = unread > 0
            ? 'Tienes $unread notificación(es) pendiente(s). La más reciente es: ${portalRepo.notifications.first.title}.'
            : 'No tienes notificaciones pendientes.';
        return {
          'intent_type': 'query',
          'action': 'query_notifications',
          'target_route': '/patient/notifications',
          'spoken_reply': reply,
          'requires_confirmation': false,
          'dialog_state': <String, dynamic>{},
        };
      }
      final extractedSyms = _extractSymptoms(transcript);
      if (norm.contains('registrar') && norm.contains('sintoma') ||
          (extractedSyms.isNotEmpty && (norm.contains('tengo ') || norm.contains('registra ') || norm.contains('siento ')))) {
        return _localSymptomFlow(transcript, norm, {}, patientId);
      }
      if (norm.contains('sintoma') || norm.contains('evolucion')) {
        final logs = portalRepo.symptomLogs;
        final reply = logs.isNotEmpty
            ? 'En tu último registro reportaste: ${logs.first.symptoms.join(", ")}, evolución ${logs.first.perceivedEvolution} e intensidad ${logs.first.intensityScore} de 10.'
            : 'Aún no tienes síntomas recientes registrados.';
        return {
          'intent_type': 'query',
          'action': 'query_evolution',
          'target_route': '/patient/evolution',
          'spoken_reply': reply,
          'requires_confirmation': false,
          'dialog_state': <String, dynamic>{},
        };
      }
      if (norm.contains('estudio') || norm.contains('radiografia') || norm.contains('resultado')) {
        final pub = portalRepo.studies;
        final reply = pub.isNotEmpty
            ? 'Tu último estudio disponible es ${pub.first.title}. ${pub.first.aiSimpleLanguageExplanation ?? pub.first.medicalReport ?? ""}'
            : 'Abriendo la sección Mis estudios.';
        return {
          'intent_type': 'query',
          'action': 'query_studies',
          'target_route': '/patient/studies',
          'spoken_reply': reply,
          'requires_confirmation': false,
          'dialog_state': <String, dynamic>{},
        };
      }
      if (norm.contains('asma') || norm.contains('epoc') || norm.contains('inhalador') || norm.contains('educa')) {
        final art = catalogRepo.articles.first;
        return {
          'intent_type': 'query',
          'action': 'query_education',
          'target_route': '/patient/centers',
          'spoken_reply': '${art.title}: ${art.summary}',
          'requires_confirmation': false,
          'dialog_state': <String, dynamic>{},
        };
      }
    } else {
      // Rol Médico (Fallback local)
      if (norm.contains('observacion') || norm.contains('dictar')) {
        return {
          'intent_type': 'slot_filling',
          'action': 'prompt_doctor_dictation',
          'target_route': '/consultation/live',
          'spoken_reply': 'Puedes dictar la observación clínica ahora. Te mostraré el texto transcrito para confirmarlo antes de guardar.',
          'requires_confirmation': false,
          'dialog_state': {
            'active_flow': 'doctor_observation',
            'collected_slots': {'patient_id': activePatientId},
          },
        };
      }
      if (norm.contains('busca') || norm.contains('paciente') || norm.contains('ficha de')) {
        final pats = PatientRepository.instance.cachedPatients;
        for (final p in pats) {
          final fn = normalize(p.fullName);
          final parts = fn.split(' ').where((w) => w.length >= 3);
          if (fn.isNotEmpty && (norm.contains(fn) || parts.any(norm.contains))) {
            return {
              'intent_type': 'slot_filling',
              'action': 'confirm_open_patient',
              'spoken_reply': 'Encontré a ${p.fullName} (ficha ${p.medicalRecordNumber}). ¿Deseas abrir su ficha?',
              'requires_confirmation': false,
              'dialog_state': {
                'active_flow': 'patient_lookup_confirm',
                'collected_slots': {
                  'matched_patient_id': p.id,
                  'matched_patient_name': p.fullName,
                },
              },
            };
          }
        }
      }
      if (norm.contains('cita') || norm.contains('agenda')) {
        final list = appointmentsRepo.upcomingForDoctor();
        return {
          'intent_type': 'query',
          'action': 'query_doctor_agenda',
          'target_route': '/doctor/agenda',
          'spoken_reply': list.isNotEmpty
              ? 'Tienes ${list.length} cita(s) programada(s). Próxima atención: ${list.first.patientName} (${list.first.reason}).'
              : 'No tienes citas pendientes en la agenda.',
          'requires_confirmation': false,
          'dialog_state': <String, dynamic>{},
        };
      }
      if (norm.contains('alerta') || norm.contains('pendiente')) {
        final pats = PatientRepository.instance.cachedPatients;
        final alerts = pats.where((p) => p.trackingStatus.toLowerCase().contains('alerta')).toList();
        return {
          'intent_type': 'query',
          'action': 'query_alerts',
          'target_route': '/alerts-reports',
          'spoken_reply': 'Hay ${alerts.length} paciente(s) con alerta clínica activa en seguimiento.',
          'requires_confirmation': false,
          'dialog_state': <String, dynamic>{},
        };
      }
      if (norm.contains('evolucion')) {
        final pid = activePatientId ?? 'pat_001';
        return {
          'intent_type': 'query',
          'action': 'query_patient_evolution',
          'target_route': '/patients/$pid',
          'spoken_reply': 'Presentando en pantalla el historial evolutivo de los últimos treinta días del paciente.',
          'requires_confirmation': false,
          'dialog_state': <String, dynamic>{},
        };
      }
    }

    return {
      'intent_type': 'clarification',
      'action': 'clarify',
      'spoken_reply': role == 'patient'
          ? 'No comprendí del todo tu instrucción. Puedes decir por ejemplo: Ir a mis citas, Quiero registrar mis síntomas, o Mostrar mis notificaciones.'
          : 'No comprendí del todo la instrucción. Puedes decir por ejemplo: Busca a Rosa Fuentes, Abrir la agenda, Muéstrame las alertas pendientes, o Agrega una observación.',
      'requires_confirmation': false,
      'dialog_state': <String, dynamic>{},
    };
  }

  static List<String> _extractSymptoms(String raw) {
    final norm = normalize(raw);
    final out = <String>[];
    if (norm.contains('tos') && !norm.contains('sin tos')) out.add('Tos');
    if (norm.contains('garganta')) out.add('Dolor de garganta');
    if (norm.contains('falta de aire') || norm.contains('disnea') || norm.contains('ahogo')) out.add('Falta de aire');
    if (norm.contains('fiebre') && !norm.contains('sin fiebre')) out.add('Fiebre');
    if (norm.contains('silbido') || norm.contains('sibilancia')) out.add('Sibilancias');
    if (norm.contains('pecho') || norm.contains('opresion')) out.add('Opresión torácica');
    if (norm.contains('cansancio') || norm.contains('fatiga')) out.add('Fatiga');
    return out;
  }

  static int? _extractDays(String raw) {
    final norm = normalize(raw);
    final m = RegExp(r'(\d{1,3})\s*dias?').firstMatch(norm);
    if (m != null) return int.tryParse(m.group(1)!);
    for (final entry in _wordNumbers.entries) {
      if (RegExp('\\b${entry.key}\\s+dias?\\b').hasMatch(norm)) return entry.value;
    }
    return null;
  }

  static Map<String, dynamic> _localSymptomFlow(
    String raw,
    String norm,
    Map<String, dynamic> slots,
    String patientId,
  ) {
    final existing = List<String>.from(slots['symptoms'] as List? ?? []);
    for (final s in _extractSymptoms(raw)) {
      if (!existing.contains(s)) existing.add(s);
    }
    slots['symptoms'] = existing;
    final d = _extractDays(raw);
    if (d != null) slots['days'] = d;

    if (norm.contains('sever') || norm.contains('fuerte') || norm.contains('intens')) {
      slots['severity_label'] = 'Severa';
      slots['intensity_score'] = 8;
      slots['dyspnea_mmrc'] = 3;
    } else if (norm.contains('moderad') || norm.contains('regular') || norm.contains('media')) {
      slots['severity_label'] = 'Moderada';
      slots['intensity_score'] = 5;
      slots['dyspnea_mmrc'] = 2;
    } else if (norm.contains('leve') || norm.contains('suave') || norm.contains('poca')) {
      slots['severity_label'] = 'Leve';
      slots['intensity_score'] = 3;
      slots['dyspnea_mmrc'] = 1;
    }

    if (existing.isEmpty) {
      return {
        'intent_type': 'slot_filling',
        'action': 'ask_symptoms',
        'target_route': '/patient/evolution',
        'spoken_reply': 'Claro. ¿Qué síntomas tienes actualmente?',
        'requires_confirmation': false,
        'dialog_state': {'active_flow': 'symptom_registration', 'collected_slots': slots},
      };
    }

    if (slots['severity_label'] == null) {
      final dTxt = slots['days'] != null ? ' desde hace ${slots['days']} días' : '';
      return {
        'intent_type': 'slot_filling',
        'action': 'ask_symptom_severity',
        'target_route': '/patient/evolution',
        'spoken_reply': 'Entendí que tienes ${existing.join(" y ")}$dTxt. ¿Quieres agregar la intensidad de los síntomas: leve, moderada o severa?',
        'requires_confirmation': false,
        'dialog_state': {'active_flow': 'symptom_registration', 'collected_slots': slots},
      };
    }

    final sev = slots['severity_label'].toString();
    final score = slots['intensity_score'] as int? ?? 4;
    final mmrc = slots['dyspnea_mmrc'] as int? ?? 1;
    final daysStr = slots['days'] != null ? '${slots['days']} días' : 'Reciente';
    final notes = 'Síntomas por voz: ${existing.join(", ")} ($daysStr). Intensidad $sev.';

    return {
      'intent_type': 'pending_confirmation',
      'action': 'confirm_symptom_log',
      'target_route': '/patient/evolution',
      'spoken_reply': 'Estos son los datos que voy a registrar: ${existing.join(", ")}, intensidad ${sev.toLowerCase()}. ¿Confirmas?',
      'requires_confirmation': true,
      'dialog_state': <String, dynamic>{},
      'draft_action': {
        'operation': 'create_symptom_log',
        'title': 'Confirmar Registro de Síntomas',
        'patient_id': patientId,
        'summary_fields': {
          'Síntomas': existing.join(', '),
          'Evolución': daysStr,
          'Intensidad': '$sev ($score/10)',
          'Grado mMRC': '$mmrc',
        },
        'payload': {
          'symptoms': existing,
          'dyspnea_mmrc': mmrc,
          'mmrc_grade': mmrc,
          'intensity_score': score,
          'cough_level': sev,
          'fever_present': existing.contains('Fiebre'),
          'perceived_evolution': score >= 7 ? 'Peor' : 'Estable',
          'notes': notes,
          'observations': notes,
          'source': 'mobile_voice_confirmed',
        },
      },
    };
  }

  static Map<String, dynamic> _localAppointmentFlow(
    String raw,
    String norm,
    Map<String, dynamic> slots,
    String patientId,
  ) {
    final triggers = ['quiero solicitar una cita', 'solicitar una cita', 'pedir una cita', 'quiero una cita', 'solicitar cita'];
    if (!triggers.contains(norm) && slots['reason'] == null) {
      slots['reason'] = raw.trim();
    }
    if (slots['reason'] == null) {
      return {
        'intent_type': 'slot_filling',
        'action': 'ask_appointment_reason',
        'target_route': '/patient/appointments',
        'spoken_reply': 'Con gusto. ¿Cuál es el motivo de la cita que deseas solicitar?',
        'requires_confirmation': false,
        'dialog_state': {'active_flow': 'appointment_request', 'collected_slots': slots},
      };
    }

    final targetDt = DateTime.now().add(const Duration(days: 3)).copyWith(hour: 10, minute: 30);
    return {
      'intent_type': 'pending_confirmation',
      'action': 'confirm_appointment_request',
      'target_route': '/patient/appointments',
      'spoken_reply': 'Preparé tu solicitud de cita por "${slots['reason']}" para el ${targetDt.day}/${targetDt.month}/${targetDt.year}. ¿Confirmas?',
      'requires_confirmation': true,
      'dialog_state': <String, dynamic>{},
      'draft_action': {
        'operation': 'create_appointment',
        'title': 'Confirmar Solicitud de Cita',
        'patient_id': patientId,
        'summary_fields': {
          'Especialidad': 'Neumología',
          'Médico': 'Dra. Camila Valenzuela',
          'Fecha sugerida': '${targetDt.day}/${targetDt.month}/${targetDt.year} 10:30',
          'Motivo': slots['reason'].toString(),
        },
        'payload': {
          'patient_id': patientId,
          'scheduled_at': targetDt.toIso8601String(),
          'reason': slots['reason'].toString(),
          'modality': 'Presencial',
          'channel': 'mobile_voice_confirmed',
        },
      },
    };
  }

  static Map<String, dynamic> _localDoctorObservationFlow(
    String raw,
    Map<String, dynamic> slots,
    String? activePatientId,
  ) {
    final pid = slots['patient_id']?.toString() ?? activePatientId ?? 'pat_001';
    final structured = VoiceDictationResult.analyzeLocally(raw);
    return {
      'intent_type': 'pending_confirmation',
      'action': 'confirm_doctor_observation',
      'target_route': '/consultation/live',
      'spoken_reply': 'He transcrito la observación clínica. Revisa el texto en pantalla y confirma si deseas guardarlo.',
      'requires_confirmation': true,
      'dialog_state': <String, dynamic>{},
      'draft_action': {
        'operation': 'save_doctor_observation',
        'title': 'Confirmar Observación Clínica',
        'patient_id': pid,
        'summary_fields': {
          'Texto transcrito': raw,
          'Impresión sugerida': structured.clinicalImpression,
        },
        'payload': {
          'patient_id': pid,
          'status': 'finalized',
          'chief_complaint': structured.chiefComplaint,
          'clinical_history_notes': raw,
          'physical_exam': structured.physicalExam,
          'temperature': structured.temperature,
          'oxygen_saturation': structured.oxygenSaturation?.toDouble(),
          'heart_rate': structured.heartRate?.toDouble(),
          'respiratory_rate': structured.respiratoryRate?.toDouble(),
          'clinical_impression': structured.clinicalImpression,
          'treatment_plan': structured.treatmentPlan,
          'requires_xray': structured.requiresXRay,
          'is_confirmed_by_doctor': true,
        },
      },
    };
  }
}
