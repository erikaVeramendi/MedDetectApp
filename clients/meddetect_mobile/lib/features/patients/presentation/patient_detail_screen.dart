import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/speech_service.dart';
import '../../../core/voice/global_voice_controller.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/mobile_ui_kit.dart';
import '../../consultation/data/consultation_repository.dart';
import '../../consultation/domain/consultation_model.dart';
import '../../medical_images/data/medical_study_repository.dart';
import '../../medical_images/domain/medical_study_model.dart';
import '../../voice_dictation/presentation/doctor_voice_service.dart';
import '../data/patient_repository.dart';
import '../domain/patient_model.dart';

class PatientDetailScreen extends StatefulWidget {
  final String patientId;

  const PatientDetailScreen({super.key, required this.patientId});

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  PatientModel? _patient;
  List<ConsultationModel> _consultations = [];
  List<MedicalStudyModel> _studies = [];
  List<Map<String, dynamic>> _symptomLogs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final pat = await PatientRepository.instance.getPatientById(widget.patientId);
    final allCons = await ConsultationRepository().getConsultations();
    final studies = await MedicalStudyRepository.instance.fetchStudies(patientId: widget.patientId);

    List<Map<String, dynamic>> logs = [];
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.patientPortalSymptomLogs(widget.patientId));
      if (res is List) {
        logs = res.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _patient = pat;
      _consultations = allCons.where((c) => c.patientId == widget.patientId).toList();
      _studies = studies;
      _symptomLogs = logs;
      _loading = false;
    });

    if (pat != null) {
      context.read<DoctorVoiceService>().setActivePatient(pat);
      context.read<GlobalVoiceController>().setActiveDoctorPatientId(pat.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pat = _patient;

    return AppScaffold(
      currentRoute: '/patients/${widget.patientId}',
      title: pat?.fullName ?? 'Ficha clínica',
      actions: [
        if (pat != null)
          IconButton(
            tooltip: 'Escuchar resumen clínico',
            icon: const Icon(Icons.volume_up_outlined, size: 21),
            onPressed: () {
              final latest = _symptomLogs.isNotEmpty
                  ? 'Último autoreporte: ${_symptomLogs.first['perceived_evolution']}, intensidad ${_symptomLogs.first['intensity_score']} de 10.'
                  : 'Sin autoreportes recientes.';
              SpeechService.instance.speak(
                'Paciente ${pat.fullName}, ${pat.age} años, ficha ${pat.medicalRecordNumber}. '
                'Estado actual: ${pat.trackingStatus}. $latest',
              );
            },
          ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : pat == null
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: EmptyBox(
                    icon: Icons.error_outline_rounded,
                    title: 'Paciente no encontrado',
                    subtitle: 'Verifica el identificador seleccionado.',
                  ),
                )
              : Column(
                  children: [
                    Container(
                      color: MobileColors.surface,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${pat.age} años • ${pat.gender} • ${pat.medicalRecordNumber}',
                                  style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
                                ),
                              ),
                              StatusPill(
                                label: pat.trackingStatus,
                                color: pat.trackingStatus.toLowerCase().contains('alerta')
                                    ? MobileColors.danger
                                    : MobileColors.primary,
                                background: pat.trackingStatus.toLowerCase().contains('alerta')
                                    ? MobileColors.dangerSoft
                                    : MobileColors.primarySoft,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (pat.hasCopd) _tag('EPOC'),
                              if (pat.hasAsthma) _tag('Asma'),
                              if (pat.hasSmokingHistory) _tag('Tabaquismo'),
                              if (pat.hasHypertension) _tag('HTA'),
                              if (pat.hasDiabetes) _tag('Diabetes'),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TabBar(
                            controller: _tabController,
                            labelColor: MobileColors.primary,
                            unselectedLabelColor: MobileColors.inkSecondary,
                            indicatorColor: MobileColors.primary,
                            tabs: [
                              Tab(text: 'Consultas (${_consultations.length})'),
                              Tab(text: 'Evolución (${_symptomLogs.length})'),
                              Tab(text: 'Estudios (${_studies.length})'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          // Tab 1: Consultas
                          ListView(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                            children: [
                              SizedBox(
                                height: 44,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: MobileColors.primary,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: () => context.go('/consultation/live'),
                                  icon: const Icon(Icons.edit_note_rounded, size: 19),
                                  label: const Text('Registrar observación / consulta'),
                                ),
                              ),
                              const SizedBox(height: 14),
                              if (_consultations.isEmpty)
                                const EmptyBox(
                                  icon: Icons.medical_information_outlined,
                                  title: 'Sin consultas registradas',
                                  subtitle: 'Las atenciones y dictados clínicos aparecerán aquí.',
                                )
                              else
                                ..._consultations.map(
                                  (c) => CleanCard(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                DateFormat('dd/MM/yyyy • HH:mm').format(c.dateTime),
                                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MobileColors.inkSecondary),
                                              ),
                                            ),
                                            StatusPill(
                                              label: c.status.displayName,
                                              color: MobileColors.primary,
                                              background: MobileColors.primarySoft,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          c.chiefComplaint,
                                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: MobileColors.ink),
                                        ),
                                        if (c.clinicalImpression.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            c.clinicalImpression,
                                            style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary, height: 1.35),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),

                          // Tab 2: Evolución sintomática del paciente
                          ListView(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                            children: _symptomLogs.isEmpty
                                ? const [
                                    EmptyBox(
                                      icon: Icons.monitor_heart_outlined,
                                      title: 'Sin autoreportes recientes',
                                      subtitle: 'Los síntomas que reporte el paciente desde su celular aparecerán aquí.',
                                    ),
                                  ]
                                : _symptomLogs.map((log) {
                                    final dt = DateTime.tryParse(log['logged_at']?.toString() ?? '') ?? DateTime.now();
                                    final score = (log['intensity_score'] as num?)?.toInt() ?? 0;
                                    return CleanCard(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  DateFormat('dd/MM/yyyy • HH:mm').format(dt),
                                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MobileColors.inkSecondary),
                                                ),
                                              ),
                                              StatusPill(
                                                label: 'EVA $score/10 • mMRC ${log['dyspnea_mmrc'] ?? 1}',
                                                color: score >= 7 ? MobileColors.danger : MobileColors.primary,
                                                background: score >= 7 ? MobileColors.dangerSoft : MobileColors.primarySoft,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Evolución: ${log['perceived_evolution'] ?? 'Estable'} • Tos: ${log['cough_level'] ?? 'Leve'}',
                                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: MobileColors.ink),
                                          ),
                                          if (log['notes'] != null && log['notes'].toString().isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              log['notes'].toString(),
                                              style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
                                            ),
                                          ],
                                        ],
                                      ),
                                    );
                                  }).toList(),
                          ),

                          // Tab 3: Estudios RX e IA
                          ListView(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                            children: _studies.isEmpty
                                ? const [
                                    EmptyBox(
                                      icon: Icons.biotech_outlined,
                                      title: 'Sin estudios registrados',
                                      subtitle: 'Sube una radiografía desde la pestaña Estudios para analizarla con IA.',
                                    ),
                                  ]
                                : _studies.map((s) {
                                    final reviewStatus = s.doctorReviewStatus ?? 'Pendiente';
                                    final isPend = reviewStatus.toLowerCase().contains('pendiente');
                                    return CleanCard(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      onTap: () => context.go('/ai-analysis'),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.biotech_outlined, color: MobileColors.primary),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  s.studyType,
                                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: MobileColors.ink),
                                                ),
                                                Text(
                                                  s.aiSummary ?? s.processingStatus,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          StatusPill(
                                            label: reviewStatus,
                                            color: isPend ? MobileColors.warning : MobileColors.success,
                                            background: isPend ? MobileColors.warningSoft : MobileColors.successSoft,
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _tag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: MobileColors.canvas,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: MobileColors.border),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11.5, color: MobileColors.inkSecondary, fontWeight: FontWeight.w600)),
    );
  }
}
