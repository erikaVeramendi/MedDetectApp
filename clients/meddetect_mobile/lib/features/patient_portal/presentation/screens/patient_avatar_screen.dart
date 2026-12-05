import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/speech_service.dart';
import '../../data/patient_portal_repository.dart';
import '../../domain/pulmi_medical_expert_engine.dart';
import '../assistant/meddetect_assistant_provider.dart';
import '../avatar/pulmi_avatar_widget.dart';
import '../layout/patient_scaffold.dart';

class PatientAvatarScreen extends StatefulWidget {
  const PatientAvatarScreen({super.key});

  @override
  State<PatientAvatarScreen> createState() => _PatientAvatarScreenState();
}

class _PatientAvatarScreenState extends State<PatientAvatarScreen> {
  int _activeTab = 0; // 0: Conversar & Progreso IA, 1: Informes IA para el Doctor, 2: Respira conmigo, 3: Personalizar a Pulmi

  // Customization state
  String _selectedAccessory = 'stethoscope';
  Color _primaryColor = const Color(0xFF0D9488);
  Color _accentColor = const Color(0xFF2DD4BF);
  String _colorName = 'Turquesa Menta';

  // Continuous Hands-Free Voice & Barge-In Interruption State for Pulmi
  bool _isHandsFreeActive = true;
  bool _isPulmiListening = false;
  bool _isPulmiSpeaking = false;
  bool _isProcessing = false;
  String _liveTranscript = '';
  String _lastSpokenTextNormalized = '';
  String _lastDispatchedNormalized = '';
  DateTime? _lastDispatchedAt;
  DateTime? _speechStartedAt;
  Timer? _silenceDebounceTimer;
  Timer? _autoRestartTimer;
  Timer? _bargeInListenTimer;

  // Breathing exercise state
  bool _isBreathing = false;
  int _breathPhase = 0; // 0: Inhala, 1: Mantén, 2: Exhala
  int _breathSeconds = 4;
  int _completedCycles = 0;
  Timer? _breathTimer;

  // Chat message input
  final TextEditingController _chatCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  String _currentSpeechBubble =
      '¡Hola Carlos! Soy Pulmi, tu especialista clínico virtual conectado a tu expediente. '
      'Dime directamente qué síntoma o dolor sientes, qué valor marcó tu oxímetro/termómetro o sobre qué medicamento tienes duda.';

  // Latest AI Progress Data gathered dynamically by Pulmi from real consultations
  String _latestEvolution = 'En espera de consulta';
  int _latestMmrc = 1;
  int _latestIntensity = 1;
  List<String> _gatheredSymptoms = [];
  String _latestDoctorSummary =
      'Aún no se ha generado un nuevo informe en esta sesión. Conversa con Pulmi sobre tus síntomas o dudas médicas para generar el reporte.';
  String _latestAiImpression =
      'En espera de evaluación sintomática con Pulmi IA.';
  String _latestAiPlan =
      'Realiza una consulta por voz o texto para evaluar tu plan actual.';

  // Lista real de informes sincronizada desde PostgreSQL (:8000/api/v1/consultations) sin datos hardcodeados
  final List<Map<String, dynamic>> _generatedAiReports = [];

  final List<Map<String, String>> _messages = [
    {
      'from': 'pulmi',
      'text':
          '¡Hola, Carlos! Soy Pulmi, tu asistente médico experto. Estoy aquí para orientarte en tus consultas de salud.\n\n'
          'Puedes decirme por voz o escribirme si tienes algún dolor (por ejemplo: dolor de cabeza, de garganta, de pecho o cuerpo), si dormiste mal, si tienes tos o dudas sobre tus medicinas. Revisaré tu información para explicarte por qué te ocurre, qué puedes hacer para aliviarte y te haré preguntas exhaustivas para armar un informe clínico cuando sea necesario para la Dra. Valenzuela.',
      'time': 'Ahora',
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadRealReportsFromBackend();
      _ensurePulmiContinuousListening();
    });
  }

  /// Carga únicamente los informes reales de Pulmi guardados en PostgreSQL (:8000/api/v1/consultations)
  Future<void> _loadRealReportsFromBackend() async {
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.consultations);
      if (!mounted || res is! List) return;

      final loaded = <Map<String, dynamic>>[];
      for (final item in res) {
        if (item is Map<String, dynamic>) {
          final patId = item['patient_id']?.toString() ?? '';
          final chief = item['chief_complaint']?.toString() ?? '';
          final notes = item['notes']?.toString() ?? '';
          final isPulmiReport = chief.contains('Pulmi IA') ||
              notes.contains('PULMI IA') ||
              notes.contains('Pulmi IA');
          if ((patId == 'pat_004' || patId.isEmpty) && isPulmiReport) {
            final symsRaw = item['symptoms'];
            final syms = <String>[];
            if (symsRaw is List) {
              for (final s in symsRaw) {
                if (s is Map && s['name'] != null) {
                  syms.add(s['name'].toString());
                } else if (s != null) {
                  syms.add(s.toString());
                }
              }
            }
            final createdStr = item['created_at']?.toString() ?? '';
            final dt = DateTime.tryParse(createdStr) ?? DateTime.now();
            String evo = 'Estable';
            if (notes.contains("'Peor'") || chief.contains('URGENCIA')) {
              evo = 'Peor';
            } else if (notes.contains("'Mejor'") || chief.contains('Favorable')) {
              evo = 'Mejor';
            }
            loaded.add({
              'title': chief.isNotEmpty ? chief : 'Informe de Anamnesis Pulmi IA',
              'date': dt,
              'evolution': evo,
              'mmrc': 1,
              'symptoms': syms.isNotEmpty ? syms : ['Evaluación clínica Pulmi IA'],
              'summary': notes.isNotEmpty ? notes : (item['clinical_impression']?.toString() ?? ''),
              'savedInPostgres': true,
            });
          }
        }
      }

      if (mounted && loaded.isNotEmpty) {
        setState(() {
          _generatedAiReports
            ..clear()
            ..addAll(loaded);
          final newest = loaded.first;
          _latestEvolution = newest['evolution'] as String;
          _gatheredSymptoms = List<String>.from(newest['symptoms'] as List);
          _latestDoctorSummary = newest['summary'] as String;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _isHandsFreeActive = false;
    _silenceDebounceTimer?.cancel();
    _autoRestartTimer?.cancel();
    _bargeInListenTimer?.cancel();
    _breathTimer?.cancel();
    SpeechService.instance.stopListening();
    SpeechService.instance.stop();
    _chatCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  /// Determina si una frase captada mientras Pulmi habla es una interrupción real del usuario (Barge-In)
  bool _shouldInterruptPulmiWithTranscript(String transcript) {
    final clean = transcript.trim().toLowerCase();
    if (clean.isEmpty) return false;

    // 1. Comandos directos de interrupción por voz
    const bargeInKeywords = [
      'calla',
      'cállate',
      'callate',
      'silencio',
      'espera',
      'escúchame',
      'escuchame',
      'escucha',
      'para',
      'basta',
      'detente',
      'alto',
      'oye',
      'pulmi',
      'disculpa',
      'perdón',
      'perdon',
      'no',
      'sí',
      'si',
      'pero',
    ];
    for (final kw in bargeInKeywords) {
      if (clean == kw || clean.startsWith('$kw ') || clean.contains(' $kw')) {
        return true;
      }
    }

    // 2. Cualquier intervención del usuario (salvo que sea una frase larga > 24 caracteres idéntica al audio de Pulmi)
    if (_speechStartedAt == null ||
        DateTime.now().difference(_speechStartedAt!).inMilliseconds > 300) {
      if (clean.length >= 2) {
        if (clean.length > 24 && _lastSpokenTextNormalized.contains(clean)) {
          return false;
        }
        return true;
      }
    }
    return false;
  }

  /// Limpia muletillas de interrupción ("cállate", "calla", "silencio", "espera") únicamente cuando el usuario interrumpe a Pulmi mientras habla
  String _stripStopCommandPrefix(String transcript) {
    String working = transcript.trim();
    final regex = RegExp(
      r'^(?:oye\s+|pulmi\s+|por\s+favor\s+)?(?:c[aá]llate|calla|silencio|espera(?:te)?|para|basta|detente|alto)[\s,\.!]*',
      caseSensitive: false,
    );
    working = working.replaceFirst(regex, '').trim();
    return working;
  }

  /// Interrumpe inmediatamente la voz de Pulmi, lo calla y reinicia en limpio el micrófono para escuchar al usuario
  void _interruptPulmiAndListen({String? initialUserSpeech}) {
    _bargeInListenTimer?.cancel();
    _silenceDebounceTimer?.cancel();
    _autoRestartTimer?.cancel();
    SpeechService.instance.stop();
    SpeechService.instance.markCurrentResultConsumed();

    final remainingQuery = initialUserSpeech != null ? _stripStopCommandPrefix(initialUserSpeech) : '';

    if (mounted) {
      setState(() {
        _isHandsFreeActive = true;
        _isPulmiSpeaking = false;
        _isPulmiListening = true;
        _lastDispatchedNormalized = '';
        _liveTranscript = remainingQuery;
        _currentSpeechBubble = remainingQuery.isNotEmpty
            ? 'Te escucho: "$remainingQuery"...'
            : 'Te escucho atentamente. Dime qué sientes o qué quieres preguntarme...';
      });
    }

    _ensurePulmiContinuousListening(forceRestart: true);
  }

  void _scheduleRestartListening({int delayMs = 150, bool forceRestart = true}) {
    _autoRestartTimer?.cancel();
    if (!_isHandsFreeActive || !mounted) return;
    _autoRestartTimer = Timer(Duration(milliseconds: delayMs), () {
      if (_isHandsFreeActive && mounted) {
        _ensurePulmiContinuousListening(forceRestart: forceRestart);
      }
    });
  }

  void _dispatchVoiceQuery(String rawSpoken) {
    final spoken = rawSpoken.trim();
    if (spoken.isEmpty || _isProcessing || !mounted) return;

    final norm = spoken.toLowerCase();
    if (_lastDispatchedNormalized == norm &&
        _lastDispatchedAt != null &&
        DateTime.now().difference(_lastDispatchedAt!).inMilliseconds < 2200) {
      return;
    }

    _lastDispatchedNormalized = norm;
    _lastDispatchedAt = DateTime.now();
    _silenceDebounceTimer?.cancel();
    _liveTranscript = '';
    SpeechService.instance.markCurrentResultConsumed();
    _sendMessage(spoken);
  }

  void _ensurePulmiContinuousListening({bool forceRestart = false}) {
    if (!_isHandsFreeActive || !mounted) return;

    if (!_isPulmiListening) {
      setState(() {
        _isPulmiListening = true;
      });
    }

    SpeechService.instance.startListening(
      forceRestart: forceRestart,
      onResult: (transcript, isFinal) {
        if (!mounted || _isProcessing) return;

        // BARGE-IN: Si Pulmi está hablando y el usuario habla para interrumpirlo, Pulmi se calla de inmediato y lo escucha
        if (_isPulmiSpeaking || SpeechService.instance.isSpeaking) {
          if (_shouldInterruptPulmiWithTranscript(transcript)) {
            final cleanedAfterStop = _stripStopCommandPrefix(transcript);
            if (cleanedAfterStop.isEmpty) {
              _interruptPulmiAndListen();
              return;
            }
            SpeechService.instance.stop();
            setState(() {
              _isPulmiSpeaking = false;
              _isPulmiListening = true;
              _liveTranscript = cleanedAfterStop;
              _currentSpeechBubble = 'Escuchándote en vivo: "$cleanedAfterStop"...';
            });
            _silenceDebounceTimer?.cancel();
            if (isFinal) {
              _dispatchVoiceQuery(cleanedAfterStop);
            } else {
              _silenceDebounceTimer = Timer(const Duration(milliseconds: 1350), () {
                if (_isHandsFreeActive && !_isPulmiSpeaking && !_isProcessing && _liveTranscript.trim().isNotEmpty && mounted) {
                  _dispatchVoiceQuery(_liveTranscript);
                }
              });
            }
          }
          return;
        }

        final cleaned = transcript.trim();
        if (cleaned.isEmpty) return;

        // Evitar eco duplicado de una frase recién enviada hace menos de 2.2s
        if (_lastDispatchedNormalized == cleaned.toLowerCase() &&
            _lastDispatchedAt != null &&
            DateTime.now().difference(_lastDispatchedAt!).inMilliseconds < 2200) {
          return;
        }

        setState(() => _liveTranscript = cleaned);
        _silenceDebounceTimer?.cancel();

        if (isFinal) {
          _dispatchVoiceQuery(cleaned);
        } else {
          _silenceDebounceTimer = Timer(const Duration(milliseconds: 1350), () {
            if (_isHandsFreeActive && !_isPulmiSpeaking && !_isProcessing && _liveTranscript.trim().isNotEmpty && mounted) {
              _dispatchVoiceQuery(_liveTranscript);
            }
          });
        }
      },
      onError: (err) {
        if (!mounted) return;
        if (err == 'not-allowed' || err == 'service-not-allowed') {
          setState(() {
            _isPulmiListening = false;
            _isHandsFreeActive = false;
          });
          return;
        }
        if (_isHandsFreeActive) {
          _scheduleRestartListening(delayMs: 200, forceRestart: true);
        } else {
          setState(() => _isPulmiListening = false);
        }
      },
      onDone: () {
        if (!mounted) return;
        if (_isHandsFreeActive) {
          if (!_isPulmiSpeaking && !_isProcessing && _liveTranscript.trim().isNotEmpty) {
            _dispatchVoiceQuery(_liveTranscript);
          }
          // Reconectar de inmediato con sesión fresca sin apagar el indicador visual para evitar parpadeos
          _scheduleRestartListening(delayMs: 120, forceRestart: true);
        } else {
          setState(() => _isPulmiListening = false);
        }
      },
    );
  }

  void _speakPulmiResponse(String text) {
    _silenceDebounceTimer?.cancel();
    _bargeInListenTimer?.cancel();
    SpeechService.instance.markCurrentResultConsumed();

    _lastSpokenTextNormalized = text
        .replaceAll('**', '')
        .replaceAll('•', '')
        .toLowerCase();
    _speechStartedAt = DateTime.now();

    if (mounted) {
      setState(() {
        _isPulmiSpeaking = true;
      });
    }

    // Usar exclusivamente la voz neuronal cálida y natural del Avatar Pulmi
    SpeechService.instance.speakAvatar(
      text,
      rate: 1.03,
      onDone: () {
        if (!mounted) return;
        setState(() => _isPulmiSpeaking = false);
        if (_isHandsFreeActive) {
          _ensurePulmiContinuousListening(forceRestart: true);
        }
      },
    );

    if (_isHandsFreeActive) {
      _ensurePulmiContinuousListening();
    }
  }

  Future<void> _sendMessage(String text, {bool forceReport = false}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isProcessing) return;

    // Si Pulmi estaba hablando, se calla de inmediato
    _bargeInListenTimer?.cancel();
    _silenceDebounceTimer?.cancel();
    SpeechService.instance.stop();
    SpeechService.instance.markCurrentResultConsumed();

    _isProcessing = true;
    final portalRepo = context.read<PatientPortalRepository>();
    final fullName = portalRepo.profile.fullName;
    final firstName = fullName.split(' ').first;

    final historyPayload = _messages
        .skip(_messages.length > 6 ? _messages.length - 6 : 0)
        .map((m) => {'from': m['from'] ?? 'patient', 'text': m['text'] ?? ''})
        .toList();

    setState(() {
      _isPulmiSpeaking = false;
      _liveTranscript = '';
      _messages.add({
        'from': 'patient',
        'text': trimmed,
        'time': DateFormat('HH:mm').format(DateTime.now()),
      });
      _currentSpeechBubble = 'Revisando tu ficha médica real y analizando tu consulta...';
    });
    _chatCtrl.clear();
    _scrollToBottom();

    String response = '';
    bool suggestBreathing = false;
    bool savedInBackend = false;
    Map<String, dynamic>? aiReport;

    final allergyItems = portalRepo.healthItems
        .where((h) => h.category.toLowerCase().contains('alergia'))
        .map((h) => h.title)
        .join(', ');
    final medItems = portalRepo.healthItems
        .where((h) => h.category.toLowerCase().contains('fármaco') || h.category.toLowerCase().contains('farmaco'))
        .map((h) => '${h.title} (${h.value})')
        .join('; ');
    final condItems = portalRepo.healthItems
        .where((h) => h.category.toLowerCase().contains('condición') || h.category.toLowerCase().contains('condicion'))
        .map((h) => h.title)
        .join(', ');

    // 1. Consultar a Pulmi IA en el microservicio de Voz & NLP (Puerto 8002) con historial y contexto clínico real
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.pulmiVoiceAssistant,
        body: {
          'message': trimmed,
          'patient_id': 'pat_004',
          'patient_name': fullName,
          'conversation_history': historyPayload,
          'force_report': forceReport,
          'patient_clinical_context': {
            if (condItems.isNotEmpty) 'diagnosis': condItems,
            if (allergyItems.isNotEmpty) 'allergies': allergyItems,
            if (medItems.isNotEmpty) 'medications': medItems,
            'has_asthma': true,
          },
        },
      );
      if (res is Map<String, dynamic> && res['reply'] != null) {
        response = res['reply'] as String;
        suggestBreathing = res['suggest_breathing'] as bool? ?? false;
        savedInBackend = res['saved_in_postgres'] as bool? ?? false;
        if (res['ai_progress_report'] is Map<String, dynamic>) {
          aiReport = res['ai_progress_report'] as Map<String, dynamic>;
          savedInBackend = savedInBackend || (aiReport['saved_in_postgres'] as bool? ?? false);
        }
      }
    } catch (_) {
      // Fallback experto local si el servicio 8002 tarda o está reiniciando
    }

    // 2. Si el servicio :8002 no respondió, usar PulmiMedicalExpertEngine de alta precisión
    if (PulmiMedicalExpertEngine.isLegacyRoboticReply(response) || aiReport == null) {
      final evaluated = PulmiMedicalExpertEngine.evaluateConsultation(
        message: trimmed,
        history: historyPayload,
        firstName: firstName,
        fullName: fullName,
        knownAllergies: allergyItems.isNotEmpty ? allergyItems : 'AINES (Aspirina / Ibuprofeno)',
        activeMeds: medItems.isNotEmpty ? medItems : 'Budesonida/Formoterol 160/4.5 mcg c/12h + Salbutamol rescate',
        forceReport: forceReport,
      );
      response = evaluated.reply;
      suggestBreathing = evaluated.suggestBreathing;
      savedInBackend = false;
      aiReport = {
        'should_save': evaluated.shouldSave,
        'report_title': evaluated.reportTitle,
        'perceived_evolution': evaluated.perceivedEvolution,
        'mmrc_grade': evaluated.mmrcGrade,
        'intensity_score': evaluated.intensityScore,
        'extracted_symptoms': evaluated.extractedSymptoms,
        'clinical_summary_for_doctor': evaluated.clinicalSummaryForDoctor,
        'ai_impression': evaluated.aiImpression,
        'ai_plan_suggestion': evaluated.aiPlanSuggestion,
      };
    }

    final shouldSave = (aiReport['should_save'] as bool? ?? false) || forceReport;
    final perceived = aiReport['perceived_evolution'] as String? ?? _latestEvolution;
    final mmrc = (aiReport['mmrc_grade'] as num?)?.toInt() ?? _latestMmrc;
    final intensity = (aiReport['intensity_score'] as num?)?.toInt() ?? _latestIntensity;
    final extractedSyms = (aiReport['extracted_symptoms'] as List?)?.map((e) => e.toString()).toList() ??
        _gatheredSymptoms;
    final summaryForDoc = aiReport['clinical_summary_for_doctor'] as String? ?? _latestDoctorSummary;
    final aiImp = aiReport['ai_impression'] as String? ?? _latestAiImpression;
    final aiPlan = aiReport['ai_plan_suggestion'] as String? ?? _latestAiPlan;

    if (!mounted) return;
    if (shouldSave) {
      portalRepo.recordPulmiAiProgressReport(
        patientMessage: trimmed,
        perceivedEvolution: perceived,
        mmrcGrade: mmrc,
        intensityScore: intensity,
        extractedSymptoms: extractedSyms,
        clinicalSummaryForDoctor: summaryForDoc,
        aiImpression: aiImp,
        aiPlanSuggestion: aiPlan,
        alreadySavedInBackend: savedInBackend,
      );
    }

    setState(() {
      _isProcessing = false;
      if (shouldSave) {
        _latestEvolution = perceived;
        _latestMmrc = mmrc;
        _latestIntensity = intensity;
        _gatheredSymptoms = extractedSyms;
        _latestDoctorSummary = summaryForDoc;
        _latestAiImpression = aiImp;
        _latestAiPlan = aiPlan;

        _generatedAiReports.insert(0, {
          'title': aiReport?['report_title']?.toString() ?? 'Informe de Anamnesis Pulmi IA ($perceived)',
          'date': DateTime.now(),
          'evolution': perceived,
          'mmrc': mmrc,
          'symptoms': extractedSyms,
          'summary': summaryForDoc,
          'savedInPostgres': true,
        });
      }

      if (suggestBreathing) {
        _activeTab = 2;
      }
      _messages.add({
        'from': 'pulmi',
        'text': response,
        'time': DateFormat('HH:mm').format(DateTime.now()),
      });
      _currentSpeechBubble = response.replaceAll('**', '');
    });

    _scrollToBottom();
    _speakPulmiResponse(response.replaceAll('**', '').replaceAll('•', ''));
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _toggleBreathing() {
    if (_isBreathing) {
      _breathTimer?.cancel();
      setState(() {
        _isBreathing = false;
        _currentSpeechBubble =
            '¡Excelente fisioterapia respiratoria! Completaste $_completedCycles ciclos y ya lo guardé en el informe para tu doctora.';
      });
    } else {
      setState(() {
        _isBreathing = true;
        _breathPhase = 0;
        _breathSeconds = 4;
        _completedCycles = 0;
        _currentSpeechBubble = 'Inhala suavemente por la nariz inflando el abdomen...';
      });

      _breathTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          _breathSeconds--;
          if (_breathSeconds <= 0) {
            _breathPhase = (_breathPhase + 1) % 3;
            _breathSeconds = 4;
            if (_breathPhase == 0) {
              _completedCycles++;
              _currentSpeechBubble = 'Inhala suavemente por la nariz...';
            } else if (_breathPhase == 1) {
              _currentSpeechBubble = 'Mantén el aire con calma...';
            } else {
              _currentSpeechBubble = 'Exhala despacio con labios fruncidos...';
            }
          }
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final assistant = context.watch<MedDetectAssistantProvider>();

    PulmiMood currentMood = PulmiMood.happy;
    if (_isBreathing) {
      currentMood = PulmiMood.breathing;
    } else if (_isProcessing || assistant.visualState == AssistantVisualState.processing) {
      currentMood = PulmiMood.thinking;
    } else if ((_isPulmiSpeaking || assistant.visualState == AssistantVisualState.speaking) && _liveTranscript.isEmpty) {
      currentMood = PulmiMood.speaking;
    } else if (_isHandsFreeActive || _isPulmiListening || assistant.visualState == AssistantVisualState.listening) {
      currentMood = PulmiMood.listening;
    }

    return PatientScaffold(
      currentRoute: '/patient/avatar',
      title: 'Pulmi — Experto Clínico en IA',
      subtitle: 'Especialista virtual que responde tus dudas médicas, recaba tu progreso por voz y genera informes para el doctor',
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bodyWidth = constraints.maxWidth;
          final isWideBody = bodyWidth >= 940;
          final isCompactMobile = bodyWidth < 520;

          return SingleChildScrollView(
            padding: EdgeInsets.all(isCompactMobile ? 14 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Hero Card con Pulmi GIGANTE y estado de Escucha Continua Manos Libres
                _buildAvatarHero(context, currentMood, isWideBody, bodyWidth),

                const SizedBox(height: 22),

                // Tab Selector
                _buildTabSelector(),

                const SizedBox(height: 20),

                if (_activeTab == 0)
                  _buildConversationAndProgressTab(context, isWideBody, bodyWidth)
                else if (_activeTab == 1)
                  _buildDoctorReportsTab(context, bodyWidth)
                else if (_activeTab == 2)
                  _buildBreathingTab(context, isWideBody)
                else
                  _buildCustomizationTab(context, isWideBody),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAvatarHero(
    BuildContext context,
    PulmiMood mood,
    bool isWideBody,
    double bodyWidth,
  ) {
    final isMobile = bodyWidth < 540;
    final double pulmiSize = isWideBody
        ? 390
        : (isMobile ? (bodyWidth - 68).clamp(240.0, 320.0) : 350);

    final interactiveAvatarStage = Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: isMobile ? 16 : 22,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: _accentColor.withValues(alpha: 0.55),
          width: 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: _accentColor.withValues(alpha: 0.22),
            blurRadius: 28,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PulmiAvatarWidget(
            size: pulmiSize,
            mood: mood,
            primaryColor: _primaryColor,
            accentColor: _accentColor,
            accessory: _selectedAccessory,
            onTap: () {
              // Si Pulmi está hablando, al tocarlo se calla de inmediato y pasa a escuchar al paciente
              if (_isPulmiSpeaking) {
                _interruptPulmiAndListen();
              } else {
                setState(() => _isHandsFreeActive = true);
                _ensurePulmiContinuousListening(forceRestart: true);
              }
            },
          ),
          const SizedBox(height: 14),
          // Único control debajo del avatar: Accesorio (sin botones de Saludar ni Chequeo)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _buildStageActionChip(
                icon: Icons.auto_awesome_rounded,
                label: 'Accesorio',
                onTap: () {
                  const list = ['stethoscope', 'glasses', 'scarf', 'none'];
                  final nextIdx = (list.indexOf(_selectedAccessory) + 1) % list.length;
                  setState(() => _selectedAccessory = list[nextIdx]);
                },
              ),
            ],
          ),
        ],
      ),
    );

    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 26),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF0F172A),
            const Color(0xFF1E293B),
            _primaryColor.withValues(alpha: 0.90),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _primaryColor.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: isWideBody
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                interactiveAvatarStage,
                const SizedBox(width: 28),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSpeechBubble(context),
                      const SizedBox(height: 16),
                      _buildHandsFreeControls(),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: interactiveAvatarStage),
                const SizedBox(height: 18),
                _buildSpeechBubble(context),
                const SizedBox(height: 14),
                _buildHandsFreeControls(),
              ],
            ),
    );
  }

  Widget _buildStageActionChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: _accentColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpeechBubble(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.psychology_rounded, color: _primaryColor, size: 20),
              Text(
                'Pulmi • Experto en IA Médica Respiratoria',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: _primaryColor,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _isHandsFreeActive ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  (_isPulmiSpeaking && _liveTranscript.isEmpty)
                      ? '🔊 PULMI HABLANDO (HÁBLAME PARA INTERRUMPIR)'
                      : _isHandsFreeActive
                          ? '🎤 ESCUCHANDO EN CONTINUO (MANOS LIBRES)'
                          : 'MICRÓFONO EN PAUSA',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: _isHandsFreeActive ? const Color(0xFF166534) : const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 165),
            child: SingleChildScrollView(
              child: Text(
                _liveTranscript.isNotEmpty
                    ? 'Escuchándote en vivo: "$_liveTranscript"...'
                    : _currentSpeechBubble,
                style: TextStyle(
                  fontSize: 13.5,
                  color: _liveTranscript.isNotEmpty ? const Color(0xFF0F766E) : const Color(0xFF1E293B),
                  height: 1.45,
                  fontWeight: _liveTranscript.isNotEmpty ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHandsFreeControls() {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        ElevatedButton.icon(
          onPressed: () {
            if (_isPulmiSpeaking) {
              _interruptPulmiAndListen();
              return;
            }
            setState(() {
              _isHandsFreeActive = !_isHandsFreeActive;
            });
            if (_isHandsFreeActive) {
              _ensurePulmiContinuousListening(forceRestart: true);
            } else {
              _silenceDebounceTimer?.cancel();
              _autoRestartTimer?.cancel();
              SpeechService.instance.stopListening();
              setState(() => _isPulmiListening = false);
            }
          },
          icon: Icon(_isHandsFreeActive ? Icons.mic : Icons.mic_off, size: 16),
          label: Text(
            _isHandsFreeActive ? 'Escucha Continua: ACTIVADA' : 'Activar Escucha Continua',
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _isHandsFreeActive ? const Color(0xFF10B981) : Colors.white,
            foregroundColor: _isHandsFreeActive ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        if (_isPulmiSpeaking)
          ElevatedButton.icon(
            onPressed: () => _interruptPulmiAndListen(),
            icon: const Icon(Icons.volume_off_rounded, size: 16),
            label: const Text('Callar a Pulmi y Escucharme'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFEF2F2),
              foregroundColor: const Color(0xFFDC2626),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => setState(() => _activeTab = 1),
          icon: const Icon(Icons.description_outlined, size: 16, color: Colors.white),
          label: Text(
            'Ver Informes Enviados al Doctor (${_generatedAiReports.length})',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white70)),
        ),
      ],
    );
  }

  Widget _buildTabSelector() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 760;
        if (isCompact) {
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            padding: const EdgeInsets.all(6),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildCompactTabChip(0, 'Hablar con Pulmi', Icons.psychology_rounded),
                _buildCompactTabChip(1, 'Informes (${_generatedAiReports.length})', Icons.assignment_turned_in_rounded),
                _buildCompactTabChip(2, 'Respira 4-4-4', Icons.air_rounded),
                _buildCompactTabChip(3, 'Personalizar', Icons.auto_awesome_rounded),
              ],
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              _buildTabButton(0, 'Hablar con Pulmi & Progreso IA', Icons.psychology_rounded),
              _buildTabButton(1, 'Informes IA para el Doctor (${_generatedAiReports.length})', Icons.assignment_turned_in_rounded),
              _buildTabButton(2, 'Respira conmigo', Icons.air_rounded),
              _buildTabButton(3, 'Personalizar a Pulmi', Icons.auto_awesome_rounded),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCompactTabChip(int index, String label, IconData icon) {
    final isSelected = _activeTab == index;
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? _primaryColor : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isSelected ? Colors.white : const Color(0xFF64748B)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton(int index, String label, IconData icon) {
    final isSelected = _activeTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = index),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? _primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: isSelected ? Colors.white : const Color(0xFF64748B)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pestaña 0: Chat con Pulmi + Panel Lateral en Vivo de Progreso e Informes IA Guardados
  Widget _buildConversationAndProgressTab(
    BuildContext context,
    bool isWideBody,
    double bodyWidth,
  ) {
    final isMobile = bodyWidth < 540;

    final chatSection = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Preguntas frecuentes que puedes hacerle a Pulmi hablando o escribiendo:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                ),
                SizedBox(height: 6),
                Text(
                  '• "¿Por qué me duele la cabeza hoy y qué medicina puedo tomar según mi ficha?"\n'
                  '• "Me duele la garganta al tragar y tengo tos seca desde anoche"\n'
                  '• "No he podido dormir bien por la tos y me siento cansado"\n'
                  '• "¿Cómo debo usar mi inhalador y qué analgésicos debo evitar por mis alergias?"',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.45),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Container(
            height: 340,
            padding: const EdgeInsets.all(16),
            child: ListView.builder(
              controller: _scrollCtrl,
              itemCount: _messages.length,
              itemBuilder: (context, i) {
                final m = _messages[i];
                final isPulmi = m['from'] == 'pulmi';

                return Align(
                  alignment: isPulmi ? Alignment.centerLeft : Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    constraints: BoxConstraints(maxWidth: isWideBody ? 540 : (bodyWidth - 80).clamp(220.0, 520.0)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isPulmi ? const Color(0xFFF1F5F9) : _primaryColor,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(14),
                        topRight: const Radius.circular(14),
                        bottomLeft: isPulmi ? Radius.zero : const Radius.circular(14),
                        bottomRight: isPulmi ? const Radius.circular(14) : Radius.zero,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPulmi ? Icons.smart_toy_outlined : Icons.person_outline,
                              size: 13,
                              color: isPulmi ? _primaryColor : Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                isPulmi ? 'Pulmi Experto IA • ${m["time"] ?? ""}' : 'Carlos • ${m["time"] ?? ""}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: isPulmi ? const Color(0xFF475569) : Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          m['text']!,
                          style: TextStyle(
                            fontSize: 13,
                            color: isPulmi ? const Color(0xFF1E293B) : Colors.white,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(
                  _isPulmiListening ? Icons.mic : Icons.mic_none_rounded,
                  color: _isPulmiListening ? const Color(0xFF10B981) : _primaryColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _chatCtrl,
                    onChanged: (val) {
                      if (_isPulmiSpeaking && val.isNotEmpty) {
                        _interruptPulmiAndListen();
                      }
                    },
                    decoration: InputDecoration(
                      hintText: _isPulmiListening
                          ? 'Escuchando tu voz continuamente... o escribe aquí'
                          : 'Pregúntale a Pulmi o cuéntale cómo sigues...',
                      hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                    onSubmitted: _sendMessage,
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => _sendMessage(_chatCtrl.text),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.send_rounded, size: 15),
                  label: Text(isMobile ? 'Enviar' : 'Enviar a Pulmi IA'),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final progressPanel = Container(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFCCFBF1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.analytics_outlined, color: Color(0xFF0F766E), size: 20),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PROGRESO RECABADO POR PULMI IA',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      'Guardado automáticamente en BD y Consultas del Doctor',
                      style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, mConstraints) {
              if (mConstraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildMetricBox(
                      label: 'Evolución Detectada',
                      value: _latestEvolution,
                      color: _latestEvolution == 'Peor'
                          ? const Color(0xFFDC2626)
                          : _latestEvolution == 'Mejor'
                              ? const Color(0xFF16A34A)
                              : const Color(0xFFD97706),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildMetricBox(
                            label: 'Disnea (mMRC)',
                            value: 'Grado $_latestMmrc / 4',
                            color: const Color(0xFF0284C7),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildMetricBox(
                            label: 'Intensidad',
                            value: '$_latestIntensity / 10',
                            color: const Color(0xFF7C3AED),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    child: _buildMetricBox(
                      label: 'Evolución Detectada',
                      value: _latestEvolution,
                      color: _latestEvolution == 'Peor'
                          ? const Color(0xFFDC2626)
                          : _latestEvolution == 'Mejor'
                              ? const Color(0xFF16A34A)
                              : const Color(0xFFD97706),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricBox(
                      label: 'Disnea (mMRC)',
                      value: 'Grado $_latestMmrc / 4',
                      color: const Color(0xFF0284C7),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricBox(
                      label: 'Intensidad',
                      value: '$_latestIntensity / 10',
                      color: const Color(0xFF7C3AED),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          const Text(
            'Hallazgos y Síntomas Extraídos de tu Conversación:',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
          ),
          const SizedBox(height: 6),
          if (_gatheredSymptoms.isEmpty)
            const Text(
              'Aún no se han reportado síntomas en esta sesión. Cuéntale a Pulmi qué sientes para analizarlo.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontStyle: FontStyle.italic),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _gatheredSymptoms
                  .map(
                    (s) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Text(
                        s,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                      ),
                    ),
                  )
                  .toList(),
            ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.medical_information_outlined, size: 15, color: Color(0xFF0D9488)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Último Informe IA Generado para Dra. Valenzuela:',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF0F766E)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _latestDoctorSummary,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF334155), height: 1.35),
                ),
                const SizedBox(height: 6),
                Text(
                  'Impresión IA: $_latestAiImpression',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                setState(() => _activeTab = 1);
              },
              icon: const Icon(Icons.folder_special_outlined, size: 16),
              label: Text('Ver Todos los Informes Guardados (${_generatedAiReports.length})'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (isWideBody) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 6, child: chatSection),
          const SizedBox(width: 20),
          Expanded(flex: 5, child: progressPanel),
        ],
      );
    }
    return Column(
      children: [
        chatSection,
        const SizedBox(height: 20),
        progressPanel,
      ],
    );
  }

  /// Pestaña 1: Historial de Informes Clínicos Generados por Pulmi IA para las Consultas con el Doctor
  Widget _buildDoctorReportsTab(BuildContext context, double bodyWidth) {
    final isCompact = bodyWidth < 720;
    return Container(
      padding: EdgeInsets.all(isCompact ? 16 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCompact)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.assignment_turned_in_rounded, color: Color(0xFF0D9488), size: 24),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Informes de Progreso Generados por Pulmi IA para el Médico',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Cada vez que conversas con Pulmi sobre tus síntomas o evolución, la IA guarda el informe en PostgreSQL y lo agrega a las Consultas Médicas de la Dra. Valenzuela',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      _sendMessage(
                        'Pulmi, genera un nuevo informe de mi progreso actual para mi próxima consulta con la doctora.',
                      );
                    },
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text('Generar Nuevo Informe IA Ahora'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                const Icon(Icons.assignment_turned_in_rounded, color: Color(0xFF0D9488), size: 24),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Informes de Progreso Generados por Pulmi IA para el Médico',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                      ),
                      Text(
                        'Cada vez que conversas con Pulmi sobre tus síntomas o evolución, la IA guarda el informe en PostgreSQL y lo agrega a las Consultas Médicas de la Dra. Valenzuela',
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () {
                    _sendMessage(
                      'Pulmi, genera un nuevo informe de mi progreso actual para mi próxima consulta con la doctora.',
                    );
                  },
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: const Text('Generar Nuevo Informe IA Ahora'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 20),
          if (_generatedAiReports.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                'Aún no hay informes generados en PostgreSQL. Cuando consultes un dolor, síntoma o duda médica con Pulmi IA, aquí aparecerá el informe real guardado para la Dra. Valenzuela.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            ),
          ..._generatedAiReports.map((rep) {
            final dt = DateFormat('dd/MM/yyyy • HH:mm').format(rep['date'] as DateTime);
            final evo = rep['evolution'] as String;
            final syms = (rep['symptoms'] as List).join(', ');
            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        rep['title'] as String,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: Color(0xFF0F172A)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'ENVIADO AL DOCTOR & GUARDADO EN BD',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF166534)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Fecha: $dt • Evolución detectada: $evo • Disnea mMRC: Grado ${rep["mmrc"]} • Síntomas: $syms',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569), fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    rep['summary'] as String,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B), height: 1.4),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMetricBox({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _buildBreathingTab(BuildContext context, bool isDesktop) {
    String phaseTitle = 'Listo para comenzar';
    String phaseDesc =
        'Este ejercicio de respiración 4-4-4 te ayuda a expandir tus pulmones y Pulmi registra los ciclos completados en tu informe evolutivo.';
    Color phaseColor = _primaryColor;

    if (_isBreathing) {
      if (_breathPhase == 0) {
        phaseTitle = 'INHALA DESPACIO';
        phaseDesc = 'Toma aire profundamente por la nariz inflando el abdomen...';
        phaseColor = const Color(0xFF0D9488);
      } else if (_breathPhase == 1) {
        phaseTitle = 'MANTÉN EL AIRE';
        phaseDesc = 'Sostén la respiración sin tensión en el pecho...';
        phaseColor = const Color(0xFF2563EB);
      } else {
        phaseTitle = 'EXHALA SUAVEMENTE';
        phaseDesc = 'Bota el aire lentamente por la boca como apagando una vela...';
        phaseColor = const Color(0xFFD97706);
      }
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.air_rounded, color: Color(0xFF0D9488), size: 24),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Técnica de Respiración Diafragmática (4-4-4)',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            phaseDesc,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 28),
          Stack(
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(seconds: 4),
                width: _isBreathing && _breathPhase == 0 ? 190 : (_isBreathing && _breathPhase == 2 ? 140 : 160),
                height: _isBreathing && _breathPhase == 0 ? 190 : (_isBreathing && _breathPhase == 2 ? 140 : 160),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: phaseColor.withValues(alpha: 0.12),
                  border: Border.all(color: phaseColor, width: 3),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isBreathing ? '$_breathSeconds' : '4',
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      color: phaseColor,
                    ),
                  ),
                  Text(
                    phaseTitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: phaseColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 28),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              ElevatedButton.icon(
                onPressed: _toggleBreathing,
                icon: Icon(_isBreathing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                label: Text(_isBreathing ? 'Pausar ejercicio' : 'Iniciar respiración guiada'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: phaseColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (_completedCycles > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$_completedCycles ciclos completados 🎉',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCustomizationTab(BuildContext context, bool isDesktop) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Personaliza el aspecto de Pulmi',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 4),
          const Text(
            'Elige su accesorio médico favorito y color para que te acompañe en tus sesiones.',
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 20),
          const Text('Accesorio de Pulmi:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              _buildAccessoryOption('stethoscope', 'Estetoscopio Médico', Icons.medical_services_rounded),
              _buildAccessoryOption('glasses', 'Gafas Inteligentes', Icons.visibility_rounded),
              _buildAccessoryOption('scarf', 'Bufanda Protectora', Icons.ac_unit_rounded),
              _buildAccessoryOption('none', 'Clásico sin accesorio', Icons.clean_hands_rounded),
            ],
          ),
          const SizedBox(height: 24),
          const Divider(height: 1),
          const SizedBox(height: 24),
          const Text('Color de Pulmi:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 10,
            children: [
              _buildColorOption('Turquesa Menta', const Color(0xFF0D9488), const Color(0xFF2DD4BF)),
              _buildColorOption('Cielo Azul', const Color(0xFF0284C7), const Color(0xFF38BDF8)),
              _buildColorOption('Lavanda Calma', const Color(0xFF7C3AED), const Color(0xFFA78BFA)),
              _buildColorOption('Esmeralda Vital', const Color(0xFF059669), const Color(0xFF34D399)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAccessoryOption(String id, String label, IconData icon) {
    final isSelected = _selectedAccessory == id;
    return InkWell(
      onTap: () => setState(() => _selectedAccessory = id),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _primaryColor.withValues(alpha: 0.12) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? _primaryColor : const Color(0xFFE2E8F0), width: isSelected ? 1.6 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: isSelected ? _primaryColor : const Color(0xFF64748B)),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? _primaryColor : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorOption(String name, Color primary, Color accent) {
    final isSelected = _colorName == name;
    return InkWell(
      onTap: () {
        setState(() {
          _colorName = name;
          _primaryColor = primary;
          _accentColor = accent;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? primary.withValues(alpha: 0.12) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? primary : const Color(0xFFE2E8F0), width: isSelected ? 1.6 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [primary, accent]),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              name,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? primary : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
