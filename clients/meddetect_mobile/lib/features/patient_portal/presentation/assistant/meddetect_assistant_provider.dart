import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/speech_service.dart';
import '../../domain/pulmi_medical_expert_engine.dart';

enum AssistantVisualState {
  idle,
  listening,
  processing,
  speaking,
  error;

  String get label {
    switch (this) {
      case AssistantVisualState.idle:
        return 'En reposo';
      case AssistantVisualState.listening:
        return 'Escuchando...';
      case AssistantVisualState.processing:
        return 'Interpretando consulta...';
      case AssistantVisualState.speaking:
        return 'Respondiendo...';
      case AssistantVisualState.error:
        return 'Atención requerida';
    }
  }

  Color get color {
    switch (this) {
      case AssistantVisualState.idle:
        return const Color(0xFF0D9488); // Teal
      case AssistantVisualState.listening:
        return const Color(0xFF06B6D4); // Bright Cyan
      case AssistantVisualState.processing:
        return const Color(0xFF8B5CF6); // Purple IA
      case AssistantVisualState.speaking:
        return const Color(0xFF10B981); // Emerald Green
      case AssistantVisualState.error:
        return const Color(0xFFEF4444); // Red
    }
  }
}

class AssistantMessage {
  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final List<String>? quickActions;
  final bool isEmergencyAlert;
  final String? suggestedRoute;

  const AssistantMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.quickActions,
    this.isEmergencyAlert = false,
    this.suggestedRoute,
  });
}

class MedDetectAssistantProvider extends ChangeNotifier {
  bool _isOpen = false;
  bool _isExpanded = false;
  AssistantVisualState _visualState = AssistantVisualState.idle;
  String _currentSpokenText = '';
  double _speechRate = 1.0;

  final List<AssistantMessage> _messages = [
    AssistantMessage(
      id: 'msg_welcome',
      text: '¡Hola, Carlos! Soy Pulmi, tu asistente médico experto. Cuéntame por voz o por escrito si tienes algún dolor o síntoma hoy (como dolor de cabeza, garganta, tos, fiebre o mal descanso) o pregúntame sobre tus medicamentos. Revisaré tu información para explicarte por qué te ocurre, orientarte qué hacer y hacerte preguntas clave para dejarle un informe completo a tu doctora.',
      isUser: false,
      timestamp: DateTime.now(),
    ),
  ];

  // Getters
  bool get isOpen => _isOpen;
  bool get isPanelOpen => _isOpen;
  bool get isExpanded => _isExpanded;
  AssistantVisualState get visualState => _visualState;
  List<AssistantMessage> get messages => List.unmodifiable(_messages);
  String get currentSpokenText => _currentSpokenText;
  double get speechRate => _speechRate;

  // Actions
  void toggleOpen() {
    _isOpen = !_isOpen;
    if (!_isOpen) {
      _stopSpeakingOrListening();
    } else {
      _startContinuousListening();
    }
    notifyListeners();
  }

  void openPanel() {
    _isOpen = true;
    notifyListeners();
    _startContinuousListening();
  }

  void closePanel() {
    _isOpen = false;
    SpeechService.instance.stopListening();
    SpeechService.instance.stop();
    _stopSpeakingOrListening();
    notifyListeners();
  }

  void toggleExpanded() {
    _isExpanded = !_isExpanded;
    notifyListeners();
  }

  void setSpeechRate(double rate) {
    _speechRate = rate.clamp(0.7, 1.5);
    notifyListeners();
  }

  void _stopSpeakingOrListening() {
    _visualState = AssistantVisualState.idle;
    _currentSpokenText = '';
  }

  void clearConversation() {
    _messages.clear();
    _messages.add(
      AssistantMessage(
        id: 'msg_reset',
        text: 'Conversación reiniciada. ¿En qué más puedo orientarte?',
        isUser: false,
        timestamp: DateTime.now(),
        quickActions: [
          'Abre mis estudios',
          'Registrar síntomas de hoy',
          '¿Cómo va mi evolución?',
        ],
      ),
    );
    _visualState = AssistantVisualState.idle;
    notifyListeners();
  }

  void _startContinuousListening({Function(String transcript)? onTranscriptReady}) {
    if (!_isOpen || _visualState == AssistantVisualState.speaking) return;
    final speech = SpeechService.instance;
    _visualState = AssistantVisualState.listening;
    notifyListeners();

    String captured = '';
    speech.startListening(
      onResult: (transcript, isFinal) {
        captured = transcript;
        if (isFinal && transcript.trim().isNotEmpty) {
          speech.stopListening();
          _visualState = AssistantVisualState.processing;
          notifyListeners();
          if (onTranscriptReady != null) {
            onTranscriptReady(transcript);
            _visualState = AssistantVisualState.idle;
            notifyListeners();
          } else {
            sendMessage(transcript);
          }
        }
      },
      onError: (err) {
        if (_isOpen && err != 'not-allowed' && err != 'service-not-allowed') {
          Future.delayed(const Duration(milliseconds: 350), () {
            if (_isOpen && _visualState != AssistantVisualState.speaking) {
              _startContinuousListening(onTranscriptReady: onTranscriptReady);
            }
          });
        } else if (_visualState == AssistantVisualState.listening) {
          _visualState = AssistantVisualState.idle;
          notifyListeners();
        }
      },
      onDone: () {
        if (_visualState == AssistantVisualState.listening) {
          if (captured.trim().isNotEmpty) {
            final spoken = captured.trim();
            captured = '';
            _visualState = AssistantVisualState.processing;
            notifyListeners();
            sendMessage(spoken);
          } else if (_isOpen) {
            Future.delayed(const Duration(milliseconds: 300), () {
              if (_isOpen && _visualState != AssistantVisualState.speaking) {
                _startContinuousListening(onTranscriptReady: onTranscriptReady);
              }
            });
          }
        }
      },
    );
  }

  /// Interrumpe inmediatamente la voz de Pulmi y pasa a escuchar al paciente (Barge-In)
  void interruptSpeakingAndListen() {
    if (_visualState == AssistantVisualState.speaking || SpeechService.instance.isSpeaking) {
      SpeechService.instance.stop();
      _currentSpokenText = '';
      _visualState = AssistantVisualState.listening;
      notifyListeners();
      _startContinuousListening();
    }
  }

  /// Captura de voz real en el navegador (Web Speech API) con modo continuo manos libres e interrupción
  void toggleListening({Function(String transcript)? onTranscriptReady}) {
    final speech = SpeechService.instance;
    if (_visualState == AssistantVisualState.speaking || speech.isSpeaking) {
      interruptSpeakingAndListen();
      return;
    }
    if (_visualState == AssistantVisualState.listening) {
      speech.stopListening();
      _visualState = AssistantVisualState.idle;
      notifyListeners();
      return;
    }
    _startContinuousListening(onTranscriptReady: onTranscriptReady);
  }

  Future<void> sendMessage(String text, {BuildContext? context, Function(String route)? onNavigate, Function(Map<String, dynamic> data)? onDraftSymptom}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    // Si Pulmi estaba hablando, se calla de inmediato al recibir nueva consulta
    SpeechService.instance.stop();
    _currentSpokenText = '';

    // Add user message
    _messages.add(
      AssistantMessage(
        id: 'user_${DateTime.now().millisecondsSinceEpoch}',
        text: clean,
        isUser: true,
        timestamp: DateTime.now(),
      ),
    );

    _visualState = AssistantVisualState.processing;
    notifyListeners();

    await Future.delayed(const Duration(milliseconds: 650));

    // Process intent
    final lower = clean.toLowerCase();

    // 1. EMERGENCY CHECK (Strict safety rule)
    if (lower.contains('no puedo respirar') ||
        lower.contains('falta de aire grave') ||
        lower.contains('asfixia') ||
        lower.contains('labios morados') ||
        lower.contains('labios azules') ||
        lower.contains('dolor opresivo') ||
        lower.contains('desmayo') ||
        lower.contains('sangre')) {
      _visualState = AssistantVisualState.speaking;
      _messages.add(
        AssistantMessage(
          id: 'bot_emg_${DateTime.now().millisecondsSinceEpoch}',
          text: '⚠️ ATENCIÓN MÉDICA URGENTE: Los síntomas que mencionas pueden requerir atención inmediata presencial. Por favor acude de inmediato al Servicio de Urgencias más cercano o comunícate al número de emergencias (131 SAMU / 911). No esperes a una respuesta por este portal.',
          isUser: false,
          timestamp: DateTime.now(),
          isEmergencyAlert: true,
          quickActions: ['Llamar a Urgencias (131)', 'Ver centros de urgencia cercanos'],
        ),
      );
      _playTtsFeedback('Atención médica urgente. Por favor acude al servicio de urgencias más cercano.');
      notifyListeners();
      return;
    }

    // 2. EXPLICIT NAVIGATION COMMANDS ONLY (When user explicitly asks to open/go to a section)
    final isExplicitNav = lower.startsWith('abre ') ||
        lower.startsWith('abrir ') ||
        lower.startsWith('ir a ') ||
        lower.startsWith('llévame a ') ||
        lower.startsWith('llevame a ') ||
        lower.startsWith('ver mis ');

    if (isExplicitNav && (lower.contains('estudio') || lower.contains('radiografía') || lower.contains('imagen'))) {
      _visualState = AssistantVisualState.speaking;
      _messages.add(
        AssistantMessage(
          id: 'bot_${DateTime.now().millisecondsSinceEpoch}',
          text: 'Con gusto. Te llevo a "Mis estudios" para que revises tus imágenes e informes.',
          isUser: false,
          timestamp: DateTime.now(),
          suggestedRoute: '/patient/studies',
          quickActions: ['Explícame mi última radiografía', 'Me duele la cabeza hoy'],
        ),
      );
      onNavigate?.call('/patient/studies');
      notifyListeners();
      return;
    }

    if (isExplicitNav && (lower.contains('perfil') || lower.contains('mis datos') || lower.contains('contraseña'))) {
      _visualState = AssistantVisualState.speaking;
      _messages.add(
        AssistantMessage(
          id: 'bot_${DateTime.now().millisecondsSinceEpoch}',
          text: 'Te dirijo a "Mi perfil" para revisar tus datos y preferencias.',
          isUser: false,
          timestamp: DateTime.now(),
          suggestedRoute: '/patient/profile',
          quickActions: ['Cambiar preferencias de voz'],
        ),
      );
      onNavigate?.call('/patient/profile');
      notifyListeners();
      return;
    }

    if (isExplicitNav && (lower.contains('documento') || lower.contains('certificado'))) {
      _visualState = AssistantVisualState.speaking;
      _messages.add(
        AssistantMessage(
          id: 'bot_${DateTime.now().millisecondsSinceEpoch}',
          text: 'Abriendo "Mis documentos" con tus informes y recetas disponibles.',
          isUser: false,
          timestamp: DateTime.now(),
          suggestedRoute: '/patient/documents',
          quickActions: ['¿Qué medicamentos puedo tomar para el dolor?'],
        ),
      );
      onNavigate?.call('/patient/documents');
      notifyListeners();
      return;
    }

    if (isExplicitNav && (lower.contains('notifica') || lower.contains('aviso'))) {
      _visualState = AssistantVisualState.speaking;
      _messages.add(
        AssistantMessage(
          id: 'bot_${DateTime.now().millisecondsSinceEpoch}',
          text: 'Te llevo a "Notificaciones".',
          isUser: false,
          timestamp: DateTime.now(),
          suggestedRoute: '/patient/notifications',
        ),
      );
      onNavigate?.call('/patient/notifications');
      notifyListeners();
      return;
    }

    // 3. CONSULTA MÉDICA EXPERTA CON PULMI IA (:8002/api/v1/voice/pulmi-assistant)
    // Envía historial conversacional para indagación exhaustiva multi-turno y guarda informes para el doctor cuando corresponde.
    String replyText = '';
    List<String> followUpChips = [
      'Me duele en la frente (7/10) y empeora si me agacho',
      'Dormí mal anoche por la tos y me siento cansado',
      '¿Qué medicamento puedo tomar según mi ficha?',
    ];

    final historyPayload = _messages
        .skip(_messages.length > 6 ? _messages.length - 6 : 0)
        .map((m) => {'from': m.isUser ? 'patient' : 'pulmi', 'text': m.text})
        .toList();

    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.pulmiVoiceAssistant,
        body: {
          'message': clean,
          'patient_id': 'pat_004',
          'patient_name': 'Carlos Morales Vega',
          'conversation_history': historyPayload,
          'current_route': '/patient',
        },
      );
      if (res is Map<String, dynamic>) {
        if (res['reply'] != null && res['reply'].toString().trim().isNotEmpty) {
          replyText = res['reply'].toString().trim();
        }
        if (res['follow_up_questions'] is List && (res['follow_up_questions'] as List).isNotEmpty) {
          followUpChips = (res['follow_up_questions'] as List).map((e) => e.toString()).toList();
        }
        final report = res['ai_progress_report'];
        if (report is Map<String, dynamic> && report['should_save'] == true) {
          final syms = (report['extracted_symptoms'] as List?)?.map((e) => e.toString()).toList() ?? ['Consulta médica con Pulmi IA'];
          onDraftSymptom?.call({
            'symptoms': syms,
            'observations': clean,
          });
        }
      }
    } catch (_) {}

    if (PulmiMedicalExpertEngine.isLegacyRoboticReply(replyText)) {
      final evaluated = PulmiMedicalExpertEngine.evaluateConsultation(
        message: clean,
        history: historyPayload,
        firstName: 'Carlos',
        fullName: 'Carlos Morales Vega',
      );
      replyText = evaluated.reply;
      followUpChips = evaluated.followUpQuestions;
      if (evaluated.shouldSave) {
        onDraftSymptom?.call({
          'symptoms': evaluated.extractedSymptoms,
          'observations': clean,
        });
      }
    }

    _visualState = AssistantVisualState.speaking;
    _messages.add(
      AssistantMessage(
        id: 'bot_${DateTime.now().millisecondsSinceEpoch}',
        text: replyText,
        isUser: false,
        timestamp: DateTime.now(),
        quickActions: followUpChips,
      ),
    );
    _playTtsFeedback(
      replyText.replaceAll('**', '').replaceAll('•', ''),
    );
    notifyListeners();
  }

  void _playTtsFeedback(String text) {
    _currentSpokenText = text;
    SpeechService.instance.speakAvatar(
      text,
      rate: _speechRate,
      onDone: () {
        if (_visualState == AssistantVisualState.speaking) {
          _currentSpokenText = '';
          if (_isOpen) {
            Future.delayed(const Duration(milliseconds: 200), () {
              if (_isOpen) _startContinuousListening();
            });
          } else {
            _visualState = AssistantVisualState.idle;
            notifyListeners();
          }
        }
      },
    );
  }
}
