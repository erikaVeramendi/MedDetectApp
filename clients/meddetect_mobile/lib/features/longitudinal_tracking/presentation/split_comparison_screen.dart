import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../ai_analysis/presentation/widgets/grad_cam_viewer.dart';
import '../../medical_images/data/medical_study_repository.dart';
import '../../medical_images/domain/medical_study_model.dart';
import '../../voice_dictation/presentation/doctor_voice_service.dart';

class SplitComparisonScreen extends StatefulWidget {
  const SplitComparisonScreen({super.key});

  static final List<Map<String, String>> timelineEvents = [
    {
      'date': 'Hoy 14:30',
      'title': 'Control Radiológico Día 14',
      'detail': 'RX Tórax PA de control muestra reabsorción completa de la consolidación basal derecha.',
      'origin': '[Profesional] Dr. A. Soto (Radiólogo)',
      'badge': 'ESTUDIO',
    },
    {
      'date': 'Hoy 11:15',
      'title': 'Inferencia IA de Resolución',
      'detail': 'Modelo concluye estudio "Normal (Sin hallazgos)" con 95.4% de certeza. Desaparición de foco térmico.',
      'origin': '[Modelo IA] Resp-IA v2.1',
      'badge': 'IA',
    },
    {
      'date': 'Ayer 18:00',
      'title': 'Reporte de Síntomas por Paciente',
      'detail': 'Paciente refiere cese de la disnea y desaparición de expectoración purulenta tras completar antibióticos.',
      'origin': '[Paciente] Reporte ambulatorio',
      'badge': 'PACIENTE',
    },
    {
      'date': 'Hace 7 días',
      'title': 'Informe de PCR de Control',
      'detail': 'PCR descendió de 84.5 mg/L a 6.2 mg/L. Procalcitonina negativa (0.08 ng/mL).',
      'origin': '[Documento] Laboratorio Central',
      'badge': 'LABORATORIO',
    },
    {
      'date': 'Día 1 (02/10)',
      'title': 'Ingreso y Diagnóstico de NAC Derecha',
      'detail': 'Consulta de urgencia por tos productiva, fiebre y desaturación (89%). Inicio de Amoxicilina/Clavulánico.',
      'origin': '[Profesional] Dra. Camila Valenzuela',
      'badge': 'MÉDICO',
    },
  ];

  static void addTimelineEvent(Map<String, String> event) {
    timelineEvents.insert(0, event);
  }

  @override
  State<SplitComparisonScreen> createState() => _SplitComparisonScreenState();
}

class _SplitComparisonScreenState extends State<SplitComparisonScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _observationController = TextEditingController();
  bool _isMarkedAsReviewed = false;
  List<MedicalStudyModel> _studies = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadStudies();
  }

  Future<void> _loadStudies() async {
    final list = await MedicalStudyRepository.instance.fetchStudies();
    if (!mounted) return;
    setState(() => _studies = list);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _observationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      currentRoute: '/tracking',
      title: 'Seguimiento Longitudinal & Historial Integrado',
      subtitle: 'Paciente: Rosa Elena Fuentes (MRN-2024-001) • Comparador Basal vs Control & Trazabilidad',
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            context.read<DoctorVoiceService>().processDoctorCommand('Resume los cambios y la evolución desde la última atención de la paciente');
          },
          icon: const Icon(Icons.record_voice_over, size: 16),
          label: const Text('Resumir Cambios por Voz'),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: () => context.go('/patients'),
          icon: const Icon(Icons.person_outline, size: 16),
          label: const Text('Ficha Paciente'),
        ),
      ],
      body: Column(
        children: [
          // Subheader Navigation Tabs
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondaryLight,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              tabs: const [
                Tab(icon: Icon(Icons.compare_arrows_rounded, size: 18), text: 'Comparador Split-View (Basal vs Control)'),
                Tab(icon: Icon(Icons.timeline, size: 18), text: 'Cronología Longitudinal con Procedencia'),
              ],
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          // Content Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildSplitViewTab(),
                _buildTimelineTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSplitViewTab() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          // Comparative Delta Header Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: const [
                    ClinicalBadge(label: 'EVOLUCIÓN FAVORABLE', type: ClinicalBadgeType.success),
                    SizedBox(width: 12),
                    Text(
                      'Resolución radiológica de la condensación tras 14 días de tratamiento antibiótico.',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                Row(
                  children: const [
                    Text('SatO2: ', style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
                    Text('89% ➔ 97% (+8%)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF2B9348))),
                    SizedBox(width: 16),
                    Text('PCR: ', style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
                    Text('84.5 ➔ 6.2 mg/L', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF2B9348))),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Side-by-Side Dual Viewers (Real persisted radiographs from PostgreSQL)
          Expanded(
            child: Builder(
              builder: (context) {
                final basal = _studies.length >= 2
                    ? _studies.last
                    : (_studies.isNotEmpty ? _studies.first : null);
                final control = _studies.isNotEmpty ? _studies.first : null;

                return Row(
                  children: [
                    // Left Panel: Basal Study (Day 1)
                    Expanded(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    basal != null
                                        ? 'Estudio Basal (${basal.internalCode})'
                                        : 'Estudio Basal (Día 1 - Ingreso)',
                                    style: AppTypography.heading3,
                                  ),
                                  ClinicalBadge(
                                    label: basal != null
                                        ? '${basal.studyDate.day}/${basal.studyDate.month}/${basal.studyDate.year}'
                                        : '02/10/2026',
                                    type: ClinicalBadgeType.urgent,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                basal?.aiSummary ??
                                    'Condensación lobar basal derecha evidente con broncograma.',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                              ),
                              const SizedBox(height: 12),
                              Expanded(
                                child: GradCamViewer(
                                  initialOpacity: 0.6,
                                  imageUrl: basal?.imageUrl,
                                  gradcamUrl: basal?.gradCamUrl,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 16),

                    // Right Panel: Control Study (Day 14)
                    Expanded(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    control != null
                                        ? 'Estudio de Control (${control.internalCode})'
                                        : 'Estudio de Control (Post-tto)',
                                    style: AppTypography.heading3,
                                  ),
                                  ClinicalBadge(
                                    label: control != null
                                        ? '${control.studyDate.day}/${control.studyDate.month}/${control.studyDate.year}'
                                        : 'Control',
                                    type: ClinicalBadgeType.info,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                control?.aiSummary ??
                                    'Aclaramiento completo de la base pulmonar derecha.',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                              ),
                              const SizedBox(height: 12),
                              Expanded(
                                child: GradCamViewer(
                                  initialOpacity: 0.0,
                                  imageUrl: control?.imageUrl,
                                  gradcamUrl: control?.gradCamUrl,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineTab() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      children: [
        // Professional Observation Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.rate_review_outlined, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text('Añadir Observación Profesional de Evolución', style: AppTypography.heading3),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _observationController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Ingrese nota facultativa sobre la evolución (ej. paciente asintomático, alta con indicación de ejercicios respiratorios)...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        if (_observationController.text.trim().isNotEmpty) {
                          setState(() {
                            SplitComparisonScreen.timelineEvents.insert(0, {
                              'date': 'Ahora',
                              'title': 'Observación Facultativa de Evolución',
                              'detail': _observationController.text,
                              'origin': '[Profesional] Dra. Camila Valenzuela',
                              'badge': 'MÉDICO',
                            });
                            _observationController.clear();
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Observación clínica incorporada a la cronología del paciente')),
                          );
                        }
                      },
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Incorporar al Historial'),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() => _isMarkedAsReviewed = true);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Reporte marcado como REVISADO por el facultativo')),
                        );
                      },
                      icon: Icon(_isMarkedAsReviewed ? Icons.check_circle : Icons.check_circle_outline, color: const Color(0xFF2B9348)),
                      label: Text(_isMarkedAsReviewed ? 'Marcado como Revisado ✓' : 'Marcar Reporte como Revisado'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),

        // Timeline items with provenance
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.history, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text('Cronología Longitudinal con Procedencia Explícita', style: AppTypography.heading3),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Cada evento muestra su fuente explícita para evitar confundir síntomas comunicados con diagnósticos confirmados:',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                ),
                const SizedBox(height: 18),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: SplitComparisonScreen.timelineEvents.length,
                  separatorBuilder: (_, _) => const Divider(height: 24, color: AppColors.border),
                  itemBuilder: (context, index) {
                    final item = SplitComparisonScreen.timelineEvents[index];

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 110,
                          child: Text(
                            item['date']!,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textSecondaryLight),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(item['title']!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.heading)),
                                  const SizedBox(width: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceBlue,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: AppColors.pastelBlue),
                                    ),
                                    child: Text(
                                      item['origin']!,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(item['detail']!, style: const TextStyle(fontSize: 13, color: AppColors.textPrimaryLight, height: 1.3)),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
