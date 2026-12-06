import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/speech_service.dart';
import '../../../core/voice/global_voice_controller.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/mobile_ui_kit.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';
import '../../voice_dictation/domain/voice_models.dart';
import '../data/consultation_repository.dart';
import '../domain/consultation_model.dart';

class LiveConsultationScreen extends StatefulWidget {
  const LiveConsultationScreen({super.key});

  @override
  State<LiveConsultationScreen> createState() => _LiveConsultationScreenState();
}

class _LiveConsultationScreenState extends State<LiveConsultationScreen> {
  List<PatientModel> _patients = [];
  PatientModel? _selectedPatient;

  final _dictationCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _examCtrl = TextEditingController();
  final _impressionCtrl = TextEditingController();
  final _planCtrl = TextEditingController();
  final _satCtrl = TextEditingController();
  final _tempCtrl = TextEditingController();

  bool _listening = false;
  bool _structuring = false;
  bool _saving = false;
  String? _engineUsed;

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  @override
  void dispose() {
    if (_listening) SpeechService.instance.stopListening();
    _dictationCtrl.dispose();
    _reasonCtrl.dispose();
    _examCtrl.dispose();
    _impressionCtrl.dispose();
    _planCtrl.dispose();
    _satCtrl.dispose();
    _tempCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPatients() async {
    final activeId = context.read<GlobalVoiceController>().activeDoctorPatientId;
    final list = await PatientRepository.instance.getPatients();
    if (!mounted || list.isEmpty) return;
    setState(() {
      _patients = list;
      _selectedPatient = activeId != null
          ? list.firstWhere((p) => p.id == activeId, orElse: () => list.first)
          : list.first;
    });
  }

  void _toggleDictation() {
    if (_listening) {
      SpeechService.instance.stopListening();
      setState(() => _listening = false);
      return;
    }
    setState(() => _listening = true);
    SpeechService.instance.startListening(
      forceRestart: true,
      onResult: (transcript, isFinal) {
        if (!mounted) return;
        setState(() => _dictationCtrl.text = transcript);
        if (isFinal) {
          setState(() => _listening = false);
        }
      },
      onDone: () {
        if (mounted) setState(() => _listening = false);
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
  }

  Future<void> _structureWithNlp() async {
    final text = _dictationCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _structuring = true);

    VoiceDictationResult parsed;
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.structureClinicalNote,
        body: {'text': text},
      );
      if (res is Map<String, dynamic>) {
        parsed = VoiceDictationResult.fromBackendJson(res, fallbackRawText: text);
        _engineUsed = res['engine']?.toString();
      } else {
        parsed = VoiceDictationResult.analyzeLocally(text);
        _engineUsed = 'local';
      }
    } catch (_) {
      parsed = VoiceDictationResult.analyzeLocally(text);
      _engineUsed = 'local';
    }

    if (!mounted) return;
    setState(() {
      _reasonCtrl.text = parsed.chiefComplaint;
      _examCtrl.text = parsed.physicalExam;
      _impressionCtrl.text = parsed.clinicalImpression;
      _planCtrl.text = parsed.treatmentPlan;
      if (parsed.oxygenSaturation != null) _satCtrl.text = '${parsed.oxygenSaturation}';
      if (parsed.temperature != null) _tempCtrl.text = '${parsed.temperature}';
      _structuring = false;
    });
  }

  Future<void> _confirmAndSave() async {
    final pat = _selectedPatient;
    if (pat == null) return;
    final reason = _reasonCtrl.text.trim().isNotEmpty ? _reasonCtrl.text.trim() : _dictationCtrl.text.trim();
    if (reason.isEmpty) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar registro clínico', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Text(
          'Paciente: ${pat.fullName}\n'
          'Motivo: $reason\n'
          'Impresión: ${_impressionCtrl.text.trim()}\n\n'
          '¿Confirmas guardar esta consulta en PostgreSQL?',
          style: const TextStyle(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: MobileColors.primary, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _saving = true);
    final user = context.read<AuthProvider>().currentUser;
    final model = ConsultationModel(
      id: 'cst_mob_${DateTime.now().millisecondsSinceEpoch}',
      patientId: pat.id,
      patientName: pat.fullName,
      doctorId: user?.id ?? 'usr_doc_001',
      doctorName: user?.fullName ?? 'Dra. Camila Valenzuela',
      dateTime: DateTime.now(),
      status: ConsultationStatus.finalized,
      chiefComplaint: reason,
      symptoms: const [
        RespiratorySymptom(code: 'SYMP_CLI', name: 'Evaluación respiratoria', severity: 'moderate', daysOfEvolution: 3),
      ],
      clinicalHistoryNotes: _dictationCtrl.text.trim(),
      oxygenSaturation: int.tryParse(_satCtrl.text.trim()),
      temperature: double.tryParse(_tempCtrl.text.trim().replaceAll(',', '.')),
      physicalExamination: _examCtrl.text.trim().isNotEmpty ? _examCtrl.text.trim() : 'Sin hallazgos adicionales.',
      clinicalImpression: _impressionCtrl.text.trim().isNotEmpty ? _impressionCtrl.text.trim() : 'En seguimiento clínico.',
      plan: _planCtrl.text.trim().isNotEmpty ? _planCtrl.text.trim() : 'Mantener indicación vigente.',
      isConfirmedByDoctor: true,
      finalizedAt: DateTime.now(),
    );

    ConsultationRepository().saveConsultation(model);
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Consulta de ${pat.fullName} guardada en PostgreSQL.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      currentRoute: '/consultation/live',
      title: 'Consulta y dictado',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_patients.isNotEmpty) ...[
            CleanCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<PatientModel>(
                  isExpanded: true,
                  value: _selectedPatient,
                  items: _patients
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(
                            '${p.fullName} (${p.medicalRecordNumber})',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedPatient = v),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          const SectionTitle(title: 'Dictado clínico (Whisper / Ollama)'),
          CleanCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _dictationCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'Dicte o escriba los hallazgos (ej. Tos productiva 5 días, SatO2 89%, temp 38.2 °C)...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _listening ? MobileColors.danger : MobileColors.primary,
                          side: BorderSide(color: _listening ? MobileColors.danger : MobileColors.border),
                        ),
                        onPressed: _toggleDictation,
                        icon: Icon(_listening ? Icons.stop_rounded : Icons.mic_none_rounded, size: 18),
                        label: Text(_listening ? 'Detener' : 'Dictar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: MobileColors.navy,
                          foregroundColor: Colors.white,
                          elevation: 0,
                        ),
                        onPressed: _structuring ? null : _structureWithNlp,
                        child: _structuring
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Estructurar IA'),
                      ),
                    ),
                  ],
                ),
                if (_engineUsed != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Motor NLP: $_engineUsed',
                    style: const TextStyle(fontSize: 11.5, color: MobileColors.inkMuted),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 18),
          const SectionTitle(title: 'Resumen editable antes de guardar'),
          CleanCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _reasonCtrl,
                  decoration: const InputDecoration(labelText: 'Motivo de consulta', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _satCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'SatO2 (%)', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _tempCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Temp (°C)', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _examCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Examen físico', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _impressionCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Impresión diagnóstica (CIE-10)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _planCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Plan terapéutico', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MobileColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _saving ? null : _confirmAndSave,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Confirmar y guardar consulta', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
