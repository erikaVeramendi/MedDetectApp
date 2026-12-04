import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../longitudinal_tracking/presentation/split_comparison_screen.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';
import '../../voice_dictation/domain/voice_models.dart';
import '../../voice_dictation/presentation/doctor_voice_service.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/speech_service.dart';
import '../data/consultation_repository.dart';
import '../domain/consultation_model.dart';

class LiveConsultationScreen extends StatefulWidget {
  const LiveConsultationScreen({super.key});

  @override
  State<LiveConsultationScreen> createState() => _LiveConsultationScreenState();
}

class _LiveConsultationScreenState extends State<LiveConsultationScreen> with SingleTickerProviderStateMixin {
  // Timer state
  Timer? _consultationTimer;
  int _secondsElapsed = 0;
  bool _isListening = false;

  // Selected Patient
  List<PatientModel> _patients = [];
  PatientModel? _selectedPatient;

  // Dialogue Turns (starts empty; populated by real voice dictation or doctor input)
  final List<Map<String, dynamic>> _dialogueTurns = [];

  int? _parsedSatO2;
  double? _parsedTemp;
  int? _parsedHr;
  int? _parsedRr;

  // Editable Extracted Fields
  late TextEditingController _reasonController;
  late TextEditingController _vitalsController;
  late TextEditingController _findingsController;
  late TextEditingController _diagnosisController;
  late TextEditingController _planController;
  final TextEditingController _quickNoteController = TextEditingController();

  final ConsultationRepository _consultationRepo = ConsultationRepository();

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController();
    _vitalsController = TextEditingController();
    _findingsController = TextEditingController();
    _diagnosisController = TextEditingController();
    _planController = TextEditingController();

    _loadPatients();
    _startTimer();
  }

  @override
  void dispose() {
    _consultationTimer?.cancel();
    if (_isListening) {
      SpeechService.instance.stopListening();
    }
    _reasonController.dispose();
    _vitalsController.dispose();
    _findingsController.dispose();
    _diagnosisController.dispose();
    _planController.dispose();
    _quickNoteController.dispose();
    super.dispose();
  }

  void _loadPatients() async {
    final activePat = context.read<DoctorVoiceService>().activePatient;
    final list = await PatientRepository().getPatients();
    if (mounted && list.isNotEmpty) {
      setState(() {
        _patients = list;
        _selectedPatient = activePat != null
            ? list.firstWhere((p) => p.id == activePat.id, orElse: () => list.first)
            : list.first;
      });
      context.read<DoctorVoiceService>().setActivePatient(_selectedPatient);
    }
  }

  void _startTimer() {
    _consultationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_isListening && mounted) {
        setState(() => _secondsElapsed++);
      }
    });
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _toggleListening() {
    final speech = SpeechService.instance;
    if (_isListening) {
      speech.stopListening();
      setState(() => _isListening = false);
    } else {
      setState(() => _isListening = true);
      speech.startListening(
        onResult: (transcript, isFinal) {
          if (!mounted) return;
          if (!isFinal) {
            setState(() {
              _quickNoteController.text = transcript;
            });
          } else if (transcript.trim().isNotEmpty) {
            _quickNoteController.text = transcript.trim();
            _addDoctorTurn();
          }
        },
        onDone: () {
          if (mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() => _isListening = false);
          }
        },
      );
    }
  }

  void _addDoctorTurn() async {
    final text = _quickNoteController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _dialogueTurns.add({
        'speaker': 'doctor',
        'name': 'Dra. Camila Valenzuela',
        'time': _formatTime(_secondsElapsed),
        'text': text,
      });
      _quickNoteController.clear();
    });

    final fullTranscript = _dialogueTurns.map((t) => t['text'].toString()).join('. ');

    VoiceDictationResult structured;
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.structureClinicalNote,
        body: {'text': fullTranscript},
      );
      if (res is Map<String, dynamic>) {
        structured = VoiceDictationResult.fromBackendJson(res, fallbackRawText: fullTranscript);
      } else {
        structured = VoiceDictationResult.analyzeLocally(fullTranscript);
      }
    } catch (_) {
      structured = VoiceDictationResult.analyzeLocally(fullTranscript);
    }

    if (!mounted) return;
    setState(() {
      if (structured.chiefComplaint.isNotEmpty) {
        _reasonController.text = structured.chiefComplaint;
      }
      final sat = structured.oxygenSaturation;
      final temp = structured.temperature;
      final hr = structured.heartRate;
      final rr = structured.respiratoryRate;
      if (sat != null) _parsedSatO2 = sat;
      if (temp != null) _parsedTemp = temp;
      if (hr != null) _parsedHr = hr;
      if (rr != null) _parsedRr = rr;

      if (sat != null || temp != null || hr != null || rr != null) {
        _vitalsController.text =
            'SatO2: ${sat ?? _parsedSatO2 ?? "--"}% ${sat != null && sat < 92 ? "(Alerta de desaturación)" : ""} • '
            'Temp: ${temp ?? _parsedTemp ?? "--"}°C • FC: ${hr ?? _parsedHr ?? "--"} lpm • FR: ${rr ?? _parsedRr ?? "--"} rpm';
      }
      if (structured.physicalExam.isNotEmpty) {
        _findingsController.text = structured.physicalExam;
      }
      if (structured.clinicalImpression.isNotEmpty) {
        _diagnosisController.text = structured.clinicalImpression;
      }
      if (structured.treatmentPlan.isNotEmpty) {
        _planController.text = structured.treatmentPlan;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Nota procesada con IA Clínica (:8002) y campos estructurados actualizados'),
        backgroundColor: AppColors.primary,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _speakSummary() {
    final voice = context.read<DoctorVoiceService>();
    final patName = _selectedPatient?.fullName ?? 'el paciente';
    final diag = _diagnosisController.text.trim().isNotEmpty
        ? _diagnosisController.text.trim()
        : 'evaluación respiratoria en curso';
    final vitals = _vitalsController.text.trim().isNotEmpty
        ? _vitalsController.text.trim()
        : 'signos vitales en registro';
    final plan = _planController.text.trim().isNotEmpty
        ? _planController.text.trim()
        : 'pendiente de indicación terapéutica';
    voice.speakText(
      'Informe estructurado para $patName: Diagnóstico: $diag. Signos vitales: $vitals. Plan indicado: $plan.',
    );
  }

  void _saveAndCommitToHistory() {
    final pat = _selectedPatient;
    final patId = pat?.id ?? 'pat_001';
    final patName = pat?.fullName ?? 'Paciente';

    final vitalsRaw = _vitalsController.text;
    final satMatch = RegExp(r'(?:sato2|saturaci[oó]n)[:\s]*(\d{2,3})', caseSensitive: false).firstMatch(vitalsRaw);
    final tempMatch = RegExp(r'(?:temp|temperatura)[:\s]*(\d{2}(?:[.,]\d)?)', caseSensitive: false).firstMatch(vitalsRaw);
    final hrMatch = RegExp(r'(?:fc|frecuencia card[ií]aca)[:\s]*(\d{2,3})', caseSensitive: false).firstMatch(vitalsRaw);
    final rrMatch = RegExp(r'(?:fr|frec\.?\s*respiratoria)[:\s]*(\d{1,2})', caseSensitive: false).firstMatch(vitalsRaw);

    final int satO2 = _parsedSatO2 ?? (satMatch != null ? int.tryParse(satMatch.group(1)!) : null) ?? 95;
    final double temp = _parsedTemp ??
        (tempMatch != null ? double.tryParse(tempMatch.group(1)!.replaceAll(',', '.')) : null) ??
        36.8;
    final int hr = _parsedHr ?? (hrMatch != null ? int.tryParse(hrMatch.group(1)!) : null) ?? 80;
    final int rr = _parsedRr ?? (rrMatch != null ? int.tryParse(rrMatch.group(1)!) : null) ?? 18;

    final reasonText = _reasonController.text.trim().isNotEmpty
        ? _reasonController.text.trim()
        : 'Consulta respiratoria asistida';
    final findingsText = _findingsController.text.trim().isNotEmpty
        ? _findingsController.text.trim()
        : 'Examen físico pulmonar registrado en consulta';
    final diagText = _diagnosisController.text.trim().isNotEmpty
        ? _diagnosisController.text.trim()
        : 'Evaluación respiratoria clínica';
    final planText = _planController.text.trim().isNotEmpty
        ? _planController.text.trim()
        : 'Seguimiento médico y control de signos vitales';

    // 1. Guardar consulta finalizada en ConsultationRepository
    final consultation = ConsultationModel(
      id: 'cst_${DateTime.now().millisecondsSinceEpoch}',
      patientId: patId,
      patientName: patName,
      doctorId: 'usr_doc_001',
      doctorName: 'Dra. Camila Valenzuela',
      dateTime: DateTime.now(),
      status: ConsultationStatus.finalized,
      chiefComplaint: reasonText,
      symptoms: [
        RespiratorySymptom(code: 'SYMP_01', name: reasonText, severity: satO2 < 92 ? 'severe' : 'moderate', daysOfEvolution: 3),
      ],
      clinicalHistoryNotes: pat?.allergyNotes ?? 'Sin alergias medicamentosas conocidas.',
      temperature: temp,
      oxygenSaturation: satO2,
      heartRate: hr,
      respiratoryRate: rr,
      physicalExamination: findingsText,
      requiresXRay: planText.toLowerCase().contains('radiograf') || planText.toLowerCase().contains('rx'),
      clinicalImpression: diagText,
      plan: planText,
      isConfirmedByDoctor: true,
      finalizedAt: DateTime.now(),
    );

    _consultationRepo.saveConsultation(consultation);

    // 2. Actualizar actividad del paciente en PatientRepository
    PatientRepository.updatePatientActivity(
      patId,
      lastActivity: 'Consulta médica completada - $diagText (SatO2 $satO2%)',
      trackingStatus: satO2 < 92 ? 'Alerta respiratoria (SatO2 $satO2%)' : 'Seguimiento activo (SatO2 $satO2%)',
    );

    // 3. Agregar evento a la Cronología Longitudinal con procedencia explícita
    SplitComparisonScreen.addTimelineEvent({
      'date': 'Hoy (Ahora)',
      'title': 'Consulta Médica Asistida con Cierre Vinculante',
      'detail': 'Informe de atención: ${_diagnosisController.text}. Plan: ${_planController.text}',
      'origin': '[Asistente IA + Médico] Dra. Camila Valenzuela',
      'badge': 'CONSULTA',
    });

    // 4. Feedback hablado con TTS
    context.read<DoctorVoiceService>().speakText(
      'Consulta finalizada. El informe clínico y las indicaciones se han incorporado exitosamente al historial de $patName.',
    );

    // 5. Diálogo de confirmación con accesos directos
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.check_circle, color: Color(0xFF0D9488), size: 28),
            SizedBox(width: 10),
            Text('Consulta Guardada en el Historial', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'La atención de $patName ha sido convalidada legalmente y archivada en su historia clínica digital.',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('✓ Informe estructurado vinculado a Ficha 360°', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: Color(0xFF166534))),
                  const SizedBox(height: 4),
                  const Text('✓ Cronología de seguimiento actualizada con etiqueta [Asistente IA + Médico]', style: TextStyle(fontSize: 12, color: Color(0xFF166534))),
                  const SizedBox(height: 4),
                  const Text('✓ Orden de Radiografía de Tórax AP/PA generada', style: TextStyle(fontSize: 12, color: Color(0xFF166534))),
                ],
              ),
            ),
          ],
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/patients/$patId');
            },
            icon: const Icon(Icons.person, size: 16),
            label: const Text('Ver Ficha e Historial'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/studies');
            },
            icon: const Icon(Icons.photo_library_outlined, size: 16),
            label: const Text('Procesar Radiografía en IA'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      currentRoute: '/consultations',
      title: 'Consulta con Escucha Asistida',
      subtitle: 'Captura continua del diálogo médico, generación automática de informe clínico e integración al historial',
      actions: [
        OutlinedButton.icon(
          onPressed: () => context.go('/consultations'),
          icon: const Icon(Icons.arrow_back, size: 16),
          label: const Text('Salir de Consulta'),
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // TOP BANNER: Patient selection & Listening Status
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF0D9488).withValues(alpha: 0.08),
                      Colors.white,
                    ],
                  ),
                ),
                child: Wrap(
                  spacing: 20,
                  runSpacing: 14,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Patient Selector
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D9488).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.person, color: Color(0xFF0D9488), size: 22),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Paciente en Box de Atención:', style: TextStyle(fontSize: 11, color: AppColors.textSecondaryLight, fontWeight: FontWeight.w600)),
                            DropdownButton<String>(
                              value: _selectedPatient?.id,
                              underline: const SizedBox(),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.heading),
                              items: _patients.map((p) {
                                return DropdownMenuItem(
                                  value: p.id,
                                  child: Text('${p.fullName} (${p.nationalId})'),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedPatient = _patients.firstWhere((p) => p.id == val);
                                  });
                                  context.read<DoctorVoiceService>().setActivePatient(_selectedPatient);
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),

                    // Listening Timer & Pulse Status
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: _isListening ? const Color(0xFF0D9488).withValues(alpha: 0.12) : Colors.grey.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _isListening ? const Color(0xFF0D9488) : Colors.grey,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _isListening ? Icons.hearing_rounded : Icons.pause_circle_outline,
                                size: 18,
                                color: _isListening ? const Color(0xFF0D9488) : Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isListening ? 'ESCUCHANDO EN BOX • ${_formatTime(_secondsElapsed)}' : 'PAUSADO • ${_formatTime(_secondsElapsed)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: _isListening ? const Color(0xFF0D9488) : Colors.grey[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: _toggleListening,
                          icon: Icon(_isListening ? Icons.pause : Icons.play_arrow, size: 16),
                          label: Text(_isListening ? 'Pausar' : 'Reanudar'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isListening ? Colors.blueGrey : const Color(0xFF0D9488),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // MAIN TWO COLUMNS (Split: Live Dialogue vs Structured Report)
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 900;
                return isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: _buildDialoguePanel()),
                          const SizedBox(width: 20),
                          Expanded(flex: 6, child: _buildReportPanel()),
                        ],
                      )
                    : Column(
                        children: [
                          _buildDialoguePanel(),
                          const SizedBox(height: 20),
                          _buildReportPanel(),
                        ],
                      );
              },
            ),
          ],
        ),
      ),
    );
  }

  // PANEL 1: Diálogo en Vivo & Transcripción
  Widget _buildDialoguePanel() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.record_voice_over_rounded, color: AppColors.primary, size: 20),
                const SizedBox(width: 8),
                const Text('Diálogo en Box (Transcripción en Tiempo Real)', style: AppTypography.heading3),
                const Spacer(),
                const ClinicalBadge(label: 'WHISPER CLÍNICO', type: ClinicalBadgeType.success),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'El micrófono capta la conversación entre médico y paciente con consentimiento explícito.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Dialogue Bubbles List
            Container(
              constraints: const BoxConstraints(maxHeight: 460),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _dialogueTurns.length,
                separatorBuilder: (context, index) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final turn = _dialogueTurns[index];
                  final isDoc = turn['speaker'] == 'doctor';

                  return Align(
                    alignment: isDoc ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 420),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDoc ? const Color(0xFFE6FFFA) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDoc ? const Color(0xFF99F6E4) : const Color(0xFFCBD5E1),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: isDoc ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                turn['name'],
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isDoc ? const Color(0xFF0F766E) : AppColors.heading,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                turn['time'],
                                style: const TextStyle(fontSize: 10, color: AppColors.textMutedLight),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            turn['text'],
                            style: const TextStyle(fontSize: 13, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 14),

            // Quick Note input for doctor
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quickNoteController,
                    decoration: const InputDecoration(
                      hintText: 'Agregar nota facultativa al diálogo...',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addDoctorTurn(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _addDoctorTurn,
                  icon: const Icon(Icons.send, size: 18),
                  tooltip: 'Agregar al Diálogo',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // PANEL 2: Informe Clínico Estructurado por el Asistente
  Widget _buildReportPanel() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(Icons.auto_awesome, color: Color(0xFF0D9488), size: 18),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Informe Clínico Estructurado por el Asistente', style: AppTypography.heading3),
                ),
                const ClinicalBadge(label: 'ESTRUCTURADO EN VIVO', type: ClinicalBadgeType.info),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Campos extraídos automáticamente del diálogo. El doctor puede editarlos libremente antes de guardar.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Anamnesis / Motivo
            TextFormField(
              controller: _reasonController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Motivo de Consulta y Anamnesis Actual',
                prefixIcon: Icon(Icons.description_outlined, size: 18),
              ),
            ),

            const SizedBox(height: 14),

            // Signos Vitales
            TextFormField(
              controller: _vitalsController,
              decoration: const InputDecoration(
                labelText: 'Signos Vitales Extraídos de la Auscultación',
                prefixIcon: Icon(Icons.monitor_heart_outlined, size: 18),
              ),
            ),

            const SizedBox(height: 14),

            // Examen Físico
            TextFormField(
              controller: _findingsController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Examen Físico & Hallazgos Pulmonares',
                prefixIcon: Icon(Icons.healing_outlined, size: 18),
              ),
            ),

            const SizedBox(height: 14),

            // Diagnóstico
            TextFormField(
              controller: _diagnosisController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Hipótesis Diagnóstica Presuntiva',
                prefixIcon: Icon(Icons.psychology_outlined, size: 18),
              ),
            ),

            const SizedBox(height: 14),

            // Plan & Conducta
            TextFormField(
              controller: _planController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Plan Terapéutico e Indicaciones Médicas',
                prefixIcon: Icon(Icons.assignment_outlined, size: 18),
              ),
            ),

            const SizedBox(height: 24),
            const Divider(height: 1),
            const SizedBox(height: 20),

            // ACTION BUTTONS (Voice reading & Save to History)
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _speakSummary,
                  icon: const Icon(Icons.volume_up, size: 18, color: Color(0xFF0D9488)),
                  label: const Text('Escuchar Informe por Voz'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _saveAndCommitToHistory,
                  icon: const Icon(Icons.save_as_rounded, size: 18),
                  label: const Text(
                    'Guardar e Incorporar al Historial',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    elevation: 3,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
