import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';
import '../../voice_dictation/presentation/doctor_voice_service.dart';
import '../../voice_dictation/presentation/voice_dictation_dialog.dart';
import '../data/consultation_repository.dart';
import '../domain/consultation_model.dart';

class NewConsultationScreen extends StatefulWidget {
  final ConsultationModel? initialConsultation;

  const NewConsultationScreen({super.key, this.initialConsultation});

  @override
  State<NewConsultationScreen> createState() => _NewConsultationScreenState();
}

class _NewConsultationScreenState extends State<NewConsultationScreen> {
  int _currentStep = 0;
  List<PatientModel> _patients = [];
  PatientModel? _selectedPatient;

  // Form Controllers
  late final TextEditingController _chiefComplaintController;
  late final TextEditingController _symptomsDurationController;
  late final TextEditingController _clinicalHistoryNotesController;
  late final TextEditingController _physicalExamController;
  late final TextEditingController _clinicalImpressionController;
  late final TextEditingController _planController;

  // Vital Signs
  late final TextEditingController _tempController;
  late final TextEditingController _satO2Controller;
  late final TextEditingController _hrController;
  late final TextEditingController _rrController;

  // Symptoms Selection
  final Set<String> _selectedSymptoms = {};
  bool _requiresXRay = false;
  bool _isConfirmedByDoctor = false;

  final _consultationRepo = ConsultationRepository();

  @override
  void initState() {
    super.initState();
    final initC = widget.initialConsultation;
    _chiefComplaintController = TextEditingController(text: initC?.chiefComplaint ?? '');
    _symptomsDurationController = TextEditingController(
      text: initC != null && initC.symptoms.isNotEmpty
          ? initC.symptoms.first.daysOfEvolution.toString()
          : '3',
    );
    _clinicalHistoryNotesController = TextEditingController(text: initC?.clinicalHistoryNotes ?? '');
    _physicalExamController = TextEditingController(text: initC?.physicalExamination ?? '');
    _clinicalImpressionController = TextEditingController(text: initC?.clinicalImpression ?? '');
    _planController = TextEditingController(text: initC?.plan ?? '');

    _tempController = TextEditingController(text: initC?.temperature?.toString() ?? '');
    _satO2Controller = TextEditingController(text: initC?.oxygenSaturation?.toString() ?? '');
    _hrController = TextEditingController(text: initC?.heartRate?.toString() ?? '');
    _rrController = TextEditingController(text: initC?.respiratoryRate?.toString() ?? '');

    if (initC != null) {
      _selectedSymptoms.addAll(initC.symptoms.map((s) => s.name));
      _requiresXRay = initC.requiresXRay;
      _isConfirmedByDoctor = initC.isConfirmedByDoctor;
    }

    _loadPatients();
  }

  @override
  void dispose() {
    _chiefComplaintController.dispose();
    _symptomsDurationController.dispose();
    _clinicalHistoryNotesController.dispose();
    _physicalExamController.dispose();
    _clinicalImpressionController.dispose();
    _planController.dispose();
    _tempController.dispose();
    _satO2Controller.dispose();
    _hrController.dispose();
    _rrController.dispose();
    super.dispose();
  }

  void _loadPatients() async {
    final initC = widget.initialConsultation;
    final activePat = context.read<DoctorVoiceService>().activePatient;
    final list = await PatientRepository().getPatients();
    if (mounted && list.isNotEmpty) {
      PatientModel selected = list.first;
      if (initC != null) {
        selected = list.firstWhere(
          (p) => p.id == initC.patientId || p.fullName.toLowerCase() == initC.patientName.toLowerCase(),
          orElse: () => list.first,
        );
      } else if (activePat != null) {
        selected = list.firstWhere((p) => p.id == activePat.id, orElse: () => list.first);
      }
      setState(() {
        _patients = list;
        _selectedPatient = selected;
      });
      context.read<DoctorVoiceService>().setActivePatient(_selectedPatient);
    }
  }

  void _applyAssistedListening() {
    showDialog(
      context: context,
      builder: (_) => VoiceDictationDialog(
        onApplyData: (result) {
          setState(() {
            if (result.chiefComplaint.isNotEmpty) {
              _chiefComplaintController.text = result.chiefComplaint;
            }
            _symptomsDurationController.text = result.durationDays.toString();
            if (result.oxygenSaturation != null) {
              _satO2Controller.text = result.oxygenSaturation.toString();
            }
            if (result.temperature != null) {
              _tempController.text = result.temperature.toString();
            }
            if (result.heartRate != null) {
              _hrController.text = result.heartRate.toString();
            }
            if (result.respiratoryRate != null) {
              _rrController.text = result.respiratoryRate.toString();
            }
            if (result.physicalExam.isNotEmpty) {
              _physicalExamController.text = result.physicalExam;
            }
            if (result.clinicalImpression.isNotEmpty) {
              _clinicalImpressionController.text = result.clinicalImpression;
            }
            if (result.treatmentPlan.isNotEmpty) {
              _planController.text = result.treatmentPlan;
            }
            _requiresXRay = result.requiresXRay;
            if (result.symptomNames.isNotEmpty) {
              _selectedSymptoms
                ..clear()
                ..addAll(result.symptomNames);
            }
          });
        },
      ),
    );
  }

  void _saveAsDraft() {
    final model = _buildConsultationModel(status: ConsultationStatus.draft);
    _consultationRepo.saveConsultation(model);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Consulta guardada como BORRADOR. Puede retomarla en cualquier momento.'),
        backgroundColor: Colors.blueGrey,
      ),
    );
    context.go('/consultations');
  }

  void _finalizeConsultation() {
    final model = _buildConsultationModel(status: ConsultationStatus.finalized);
    final errors = model.missingMandatoryFields;

    if (errors.isNotEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: const [
              Icon(Icons.warning_amber_rounded, color: AppColors.critical),
              SizedBox(width: 8),
              Text('Campos Obligatorios Incompletos'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Para finalizar legalmente la consulta médica debe completar:'),
              const SizedBox(height: 12),
              ...errors.map((e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        const Icon(Icons.close, size: 16, color: AppColors.critical),
                        const SizedBox(width: 6),
                        Text(e, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  )),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      return;
    }

    _consultationRepo.saveConsultation(model);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Consulta FINALIZADA y convalidada exitosamente por el facultativo.'),
        backgroundColor: Color(0xFF2B9348),
      ),
    );

    if (_requiresXRay) {
      context.go('/studies');
    } else {
      context.go('/consultations');
    }
  }

  ConsultationModel _buildConsultationModel({required ConsultationStatus status}) {
    return ConsultationModel(
      id: widget.initialConsultation?.id ?? 'cst_${DateTime.now().millisecondsSinceEpoch}',
      patientId: _selectedPatient?.id ?? 'pat_001',
      patientName: _selectedPatient?.fullName ?? 'Paciente no asignado',
      doctorId: 'usr_doc_001',
      doctorName: 'Dra. Camila Valenzuela',
      dateTime: DateTime.now(),
      status: status,
      chiefComplaint: _chiefComplaintController.text,
      symptoms: _selectedSymptoms.map((s) => RespiratorySymptom(code: 'SYM', name: s)).toList(),
      clinicalHistoryNotes: _clinicalHistoryNotesController.text,
      temperature: double.tryParse(_tempController.text),
      oxygenSaturation: int.tryParse(_satO2Controller.text),
      heartRate: int.tryParse(_hrController.text),
      respiratoryRate: int.tryParse(_rrController.text),
      physicalExamination: _physicalExamController.text,
      requiresXRay: _requiresXRay,
      clinicalImpression: _clinicalImpressionController.text,
      plan: _planController.text,
      isConfirmedByDoctor: _isConfirmedByDoctor,
      finalizedAt: status == ConsultationStatus.finalized ? DateTime.now() : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      currentRoute: '/consultations',
      title: 'Consulta Médica Activa',
      subtitle: 'Triage respiratorio asistido, escucha clínica estructurada y cierre vinculante',
      actions: [
        OutlinedButton.icon(
          onPressed: _saveAsDraft,
          icon: const Icon(Icons.save_outlined, size: 16),
          label: const Text('Guardar Borrador'),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: () => context.go('/consultations'),
          icon: const Icon(Icons.arrow_back, size: 16),
          label: const Text('Volver a Lista'),
        ),
      ],
      body: Stepper(
        currentStep: _currentStep,
        type: StepperType.horizontal,
        onStepContinue: () {
          if (_currentStep < 4) {
            setState(() => _currentStep++);
          } else {
            _finalizeConsultation();
          }
        },
        onStepCancel: () {
          if (_currentStep > 0) {
            setState(() => _currentStep--);
          }
        },
        steps: [
          // Step 1: Identificación y Motivo
          Step(
            title: const Text('Identificación'),
            isActive: _currentStep >= 0,
            content: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.badge_outlined, color: AppColors.primary),
                        const SizedBox(width: 8),
                        const Text('Identificación del Paciente y Motivo de Consulta', style: AppTypography.heading3),
                        const Spacer(),
                        ElevatedButton.icon(
                          onPressed: _applyAssistedListening,
                          icon: const Icon(Icons.hearing_rounded, size: 16),
                          label: const Text('Escucha Asistida (Whisper)'),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.aqua),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<PatientModel>(
                      initialValue: _selectedPatient,
                      decoration: const InputDecoration(labelText: 'Paciente en Atención'),
                      items: _patients.map((p) {
                        return DropdownMenuItem(
                          value: p,
                          child: Text('${p.fullName} — Ficha: ${p.medicalRecordNumber} • RUT: ${p.nationalId}'),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() => _selectedPatient = val);
                        context.read<DoctorVoiceService>().setActivePatient(val);
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _chiefComplaintController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Motivo Principal de Consulta / Síntoma Cardinal',
                        helperText: 'Razón comunicada directamente por el paciente al ingresar',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _clinicalHistoryNotesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Antecedentes y Factores de Riesgo Relevantes',
                        helperText: 'Tabaquismo, EPOC, asma, comorbilidades o alergias registradas',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Step 2: Síntomas y Semiología
          Step(
            title: const Text('Síntomas'),
            isActive: _currentStep >= 1,
            content: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Semiología Respiratoria & Evolución', style: AppTypography.heading3),
                    const SizedBox(height: 8),
                    const Text('Seleccione los síntomas manifestados por el paciente durante el interrogatorio clínico:',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        'Tos Seca',
                        'Tos Productiva',
                        'Disnea de Reposo',
                        'Disnea de Esfuerzo (mMRC 2)',
                        'Sensación Febril',
                        'Dolor Torácico Pleurítico',
                        'Hemoptisis',
                        'Cianosis Periférica',
                        'Fatiga / Astenia',
                        'Estridor Laríngeo',
                      ].map((sym) {
                        final isSelected = _selectedSymptoms.contains(sym);
                        return FilterChip(
                          label: Text(sym),
                          selected: isSelected,
                          selectedColor: AppColors.primarySubtle,
                          checkmarkColor: AppColors.primary,
                          onSelected: (val) {
                            setState(() {
                              if (val) {
                                _selectedSymptoms.add(sym);
                              } else {
                                _selectedSymptoms.remove(sym);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Step 3: Signos Vitales y Examen Físico
          Step(
            title: const Text('Signos & Examen'),
            isActive: _currentStep >= 2,
            content: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Parámetros Vitales y Auscultación Pulmonar', style: AppTypography.heading3),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _satO2Controller,
                            decoration: const InputDecoration(
                              labelText: 'Saturación O2 (%)',
                              prefixIcon: Icon(Icons.speed, color: AppColors.critical),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _tempController,
                            decoration: const InputDecoration(
                              labelText: 'Temperatura (°C)',
                              prefixIcon: Icon(Icons.thermostat, color: AppColors.warning),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _hrController,
                            decoration: const InputDecoration(
                              labelText: 'Frecuencia Cardíaca (lpm)',
                              prefixIcon: Icon(Icons.favorite_border, color: AppColors.primary),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _rrController,
                            decoration: const InputDecoration(
                              labelText: 'Frec. Respiratoria (rpm)',
                              prefixIcon: Icon(Icons.air, color: AppColors.aqua),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _physicalExamController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Hallazgos de Exploración Física y Auscultación',
                        helperText: 'Describa murmullo vesicular, crepitaciones, sibilancias o signos de apremio respiratorio',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Step 4: Evaluación y Plan
          Step(
            title: const Text('Evaluación y Plan'),
            isActive: _currentStep >= 3,
            content: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Juicio Clínico y Conducta Terapéutica', style: AppTypography.heading3),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _clinicalImpressionController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Evaluación / Hipótesis Diagnóstica Profesional',
                        helperText: 'Interpretación médica facultativa (no generada automáticamente por IA)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _planController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Plan Terapéutico e Indicaciones de Seguimiento',
                        helperText: 'Medicamentos, oxigenoterapia, pautas de alarma y citas de control',
                      ),
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      title: const Text('¿Solicitar Estudio de Imagen Torácica (Radiografía)?'),
                      subtitle: const Text('Activa el módulo de procesamiento de imagen e inferencia Grad-CAM'),
                      value: _requiresXRay,
                      onChanged: (val) => setState(() => _requiresXRay = val),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Step 5: Pantalla C. Revisión y Cierre
          Step(
            title: const Text('Revisión & Cierre'),
            isActive: _currentStep >= 4,
            content: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.verified_user_outlined, color: AppColors.primary),
                        SizedBox(width: 8),
                        Text('Revisión Final y Convalidación Facultativa', style: AppTypography.heading3),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSummaryRow('Paciente:', _selectedPatient?.fullName ?? 'No asignado'),
                          _buildSummaryRow('Motivo:', _chiefComplaintController.text),
                          _buildSummaryRow('Signos Vitales:', 'SatO2: ${_satO2Controller.text}% • T°: ${_tempController.text}°C • FC: ${_hrController.text} lpm • FR: ${_rrController.text} rpm'),
                          _buildSummaryRow('Síntomas:', _selectedSymptoms.join(', ')),
                          _buildSummaryRow('Impresión Diagnóstica:', _clinicalImpressionController.text),
                          _buildSummaryRow('Plan:', _planController.text),
                          _buildSummaryRow('Estudio RX:', _requiresXRay ? 'Solicitado (Derivación a módulo de imágenes)' : 'No requerido'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    CheckboxListTile(
                      value: _isConfirmedByDoctor,
                      onChanged: (val) => setState(() => _isConfirmedByDoctor = val ?? false),
                      title: const Text(
                        'Convalido como profesional responsable la información clínica de este registro',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      subtitle: const Text(
                        'Acepto que esta evaluación profesional queda legalmente vinculada y registrada en la ficha clínica del paciente.',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondaryLight),
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: _finalizeConsultation,
                          icon: const Icon(Icons.check_circle_outline, size: 16),
                          label: const Text('Finalizar y Archivar Consulta'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2B9348),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          ),
                        ),
                        const SizedBox(width: 14),
                        OutlinedButton.icon(
                          onPressed: _saveAsDraft,
                          icon: const Icon(Icons.edit_note, size: 16),
                          label: const Text('Guardar sólo como Borrador'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 170,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textSecondaryLight)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13, color: AppColors.heading)),
          ),
        ],
      ),
    );
  }
}
