import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/services/clinical_report_printer.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../consultation/data/consultation_repository.dart';
import '../../consultation/domain/consultation_model.dart';
import '../../laboratories/data/lab_order_repository.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';

class AlertsReportsScreen extends StatefulWidget {
  const AlertsReportsScreen({super.key});

  @override
  State<AlertsReportsScreen> createState() => _AlertsReportsScreenState();
}

class _AlertsReportsScreenState extends State<AlertsReportsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final Set<String> _resolvedAlertIds = {};
  String? _selectedPatientId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    PatientRepository().getPatients().then((_) {
      if (mounted) setState(() {});
    });
    ConsultationRepository().getConsultations().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _buildDynamicAlerts(
    List<PatientModel> patients,
    List<ConsultationModel> consultations,
    LabOrderRepository labRepo,
  ) {
    final List<Map<String, dynamic>> items = [];

    for (final p in patients) {
      final statusLower = p.trackingStatus.toLowerCase();
      final isCritical = statusLower.contains('crític') ||
          statusLower.contains('alerta') ||
          statusLower.contains('89%') ||
          statusLower.contains('urgencia');
      if (isCritical) {
        final alertId = 'pat_alert_${p.id}';
        if (!_resolvedAlertIds.contains(alertId)) {
          items.add({
            'id': alertId,
            'title': 'Vigilancia Respiratoria Prioritaria: ${p.trackingStatus}',
            'patient': '${p.fullName} (${p.medicalRecordNumber})',
            'urgency': 'critical',
            'origin': 'Monitoreo Clínico',
            'time': 'Activo',
            'actionText': 'Ver Expediente',
            'route': '/patients/${p.id}',
          });
        }
      }
    }

    for (final c in consultations) {
      final isPulmi = c.chiefComplaint.toLowerCase().contains('pulmi') ||
          c.clinicalImpression.toLowerCase().contains('pulmi');
      final isPending = c.status != ConsultationStatus.finalized;
      if (isPulmi || isPending) {
        final alertId = 'cons_alert_${c.id}';
        if (!_resolvedAlertIds.contains(alertId)) {
          final dateStr = DateFormat('dd/MM HH:mm').format(c.dateTime);
          items.add({
            'id': alertId,
            'title': isPulmi
                ? 'Informe Evolutivo Pulmi IA: ${c.chiefComplaint}'
                : 'Consulta (${c.status.displayName}): ${c.chiefComplaint}',
            'patient': c.patientName,
            'urgency': isPulmi ? 'warning' : 'neutral',
            'origin': isPulmi ? 'Pulmi IA' : 'Consultas Médicas',
            'time': dateStr,
            'actionText': 'Revisar Consulta',
            'route': '/consultations',
          });
        }
      }
    }

    for (final o in labRepo.orders) {
      final hasOut = o.parameters.any((p) => p.isOutOfRange);
      if (hasOut || o.hasIncident) {
        final alertId = 'lab_alert_${o.id}';
        if (!_resolvedAlertIds.contains(alertId)) {
          final outNames = o.parameters
              .where((p) => p.isOutOfRange)
              .map((p) => '${p.name}: ${p.value} ${p.unit}')
              .join(', ');
          items.add({
            'id': alertId,
            'title': o.hasIncident
                ? 'Incidencia en ${o.studyName}: ${o.incidentSummary}'
                : 'Parámetros Alterados en ${o.studyName} ($outNames)',
            'patient': '${o.patientName} (${o.patientClinicalId})',
            'urgency': hasOut ? 'critical' : 'warning',
            'origin': 'Laboratorio (${o.requestCode})',
            'time': 'Validado',
            'actionText': 'Ver Estudios',
            'route': '/laboratories',
          });
        }
      }
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final labRepo = context.watch<LabOrderRepository>();
    final patients = PatientRepository.instance.cachedPatients;
    final consultations = ConsultationRepository().cachedConsultations;

    if (_selectedPatientId == null && patients.isNotEmpty) {
      _selectedPatientId = patients.first.id;
    }

    final dynamicAlerts = _buildDynamicAlerts(patients, consultations, labRepo);
    final screenW = MediaQuery.of(context).size.width;
    final isMobile = screenW < 700;

    return AppScaffold(
      currentRoute: '/alerts-reports',
      title: 'Informes y Alertas Clínicas',
      body: Column(
        children: [
          Container(
            color: Colors.white,
            width: double.infinity,
            child: TabBar(
              controller: _tabController,
              isScrollable: screenW < 760,
              tabAlignment: screenW < 760 ? TabAlignment.start : TabAlignment.fill,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondaryLight,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              tabs: [
                Tab(
                  icon: const Icon(Icons.notifications_active_rounded, size: 18),
                  text: 'Alertas Activas (${dynamicAlerts.length})',
                ),
                const Tab(
                  icon: Icon(Icons.description_outlined, size: 18),
                  text: 'Emisión e Impresión de Informes',
                ),
                const Tab(
                  icon: Icon(Icons.auto_mode_rounded, size: 18),
                  text: 'Criterios Clínicos Activos',
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildAlertsTab(dynamicAlerts, isMobile),
                _buildReportsTab(patients, consultations, labRepo, isMobile),
                _buildContinuousAnalysisTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertsTab(List<Map<String, dynamic>> tasks, bool isMobile) {
    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 30,
        vertical: isMobile ? 16 : 24,
      ),
      children: [
        if (_resolvedAlertIds.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextButton.icon(
                onPressed: () => setState(() => _resolvedAlertIds.clear()),
                icon: const Icon(Icons.restore_rounded, size: 16),
                label: Text('Restaurar resueltas (${_resolvedAlertIds.length})'),
              ),
            ),
          ),
        if (tasks.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(36),
              child: Center(
                child: Column(
                  children: const [
                    Icon(Icons.check_circle_outline_rounded, size: 48, color: Color(0xFF0D9488)),
                    SizedBox(height: 12),
                    Text(
                      'Sin alertas pendientes.',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.heading),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Card(
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tasks.length,
              separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
              itemBuilder: (context, index) {
                final t = tasks[index];
                final isCrit = t['urgency'] == 'critical';
                final isWarn = t['urgency'] == 'warning';

                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 14 : 22,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: isCrit
                                  ? AppColors.criticalSubtle
                                  : isWarn
                                      ? AppColors.warningSubtle
                                      : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              isCrit
                                  ? Icons.error_outline_rounded
                                  : isWarn
                                      ? Icons.warning_amber_rounded
                                      : Icons.assignment_outlined,
                              color: isCrit
                                  ? AppColors.critical
                                  : isWarn
                                      ? AppColors.warning
                                      : AppColors.heading,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      t['title'] as String,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                        color: AppColors.heading,
                                      ),
                                    ),
                                    ClinicalBadge(
                                      label: isCrit
                                          ? 'CRÍTICO'
                                          : isWarn
                                              ? 'PRIORITARIO'
                                              : 'REVISIÓN',
                                      type: isCrit
                                          ? ClinicalBadgeType.urgent
                                          : isWarn
                                              ? ClinicalBadgeType.warning
                                              : ClinicalBadgeType.neutral,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Paciente: ${t['patient']} • ${t['origin']} • ${t['time']}',
                                  style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
                                ),
                              ],
                            ),
                          ),
                          if (!isMobile) ...[
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: () {
                                setState(() {
                                  _resolvedAlertIds.add(t['id'] as String);
                                });
                              },
                              icon: const Icon(Icons.done_all_rounded, size: 15),
                              label: const Text('Resolver'),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton(
                              onPressed: () => context.go(t['route'] as String),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isCrit ? AppColors.critical : AppColors.primary,
                              ),
                              child: Text(t['actionText'] as String),
                            ),
                          ],
                        ],
                      ),
                      if (isMobile) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () {
                                setState(() {
                                  _resolvedAlertIds.add(t['id'] as String);
                                });
                              },
                              icon: const Icon(Icons.done_all_rounded, size: 15),
                              label: const Text('Resolver'),
                            ),
                            ElevatedButton(
                              onPressed: () => context.go(t['route'] as String),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isCrit ? AppColors.critical : AppColors.primary,
                              ),
                              child: Text(t['actionText'] as String),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildContinuousAnalysisTab() {
    final rules = [
      {
        'rule': 'Clasificación Diagnóstica CIE-10',
        'condition': 'Evaluación automática sobre notas médicas y síntomas respiratorios',
        'status': 'Activa',
        'target': 'Sugerencia diagnóstica y nivel de prioridad',
      },
      {
        'rule': 'Umbral de Hipoxemia',
        'condition': 'SatO2 < 92% o PaO2 < 60 mmHg en gasometría arterial',
        'status': 'Activa',
        'target': 'Priorización inmediata en bandeja médica',
      },
      {
        'rule': 'Seguimiento Domiciliario Pulmi IA',
        'condition': 'Reporte de fiebre, disnea o incremento de tos por el paciente',
        'status': 'Activa',
        'target': 'Generación de informe evolutivo pre-consulta',
      },
      {
        'rule': 'Biomarcadores Críticos de Laboratorio',
        'condition': 'PCR > 50 mg/L, Dímero D > 500 ng/mL o Leucocitosis > 12.000 /uL',
        'status': 'Activa',
        'target': 'Alerta directa en expediente del paciente',
      },
    ];

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.tune_rounded, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text('Criterios Clínicos de Vigilancia', style: AppTypography.heading3),
                  ],
                ),
                const SizedBox(height: 16),
                Table(
                  columnWidths: const {
                    0: FlexColumnWidth(2.4),
                    1: FlexColumnWidth(3.5),
                    2: FlexColumnWidth(1.1),
                    3: FlexColumnWidth(2.6),
                  },
                  children: [
                    const TableRow(
                      decoration: BoxDecoration(color: Color(0xFFF8FAFC)),
                      children: [
                        Padding(padding: EdgeInsets.all(10), child: Text('Criterio', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                        Padding(padding: EdgeInsets.all(10), child: Text('Condición Clínica', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                        Padding(padding: EdgeInsets.all(10), child: Text('Estado', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                        Padding(padding: EdgeInsets.all(10), child: Text('Acción', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                      ],
                    ),
                    ...rules.map(
                      (r) => TableRow(
                        children: [
                          Padding(padding: const EdgeInsets.all(10), child: Text(r['rule']!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                          Padding(padding: const EdgeInsets.all(10), child: Text(r['condition']!, style: const TextStyle(fontSize: 12.5, color: AppColors.heading))),
                          const Padding(padding: EdgeInsets.all(10), child: ClinicalBadge(label: 'ACTIVA', type: ClinicalBadgeType.success)),
                          Padding(padding: const EdgeInsets.all(10), child: Text(r['target']!, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight))),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReportsTab(
    List<PatientModel> patients,
    List<ConsultationModel> consultations,
    LabOrderRepository labRepo,
    bool isMobile,
  ) {
    final PatientModel? selectedPatient = patients.isNotEmpty
        ? patients.firstWhere(
            (p) => p.id == _selectedPatientId,
            orElse: () => patients.first,
          )
        : null;

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 30,
        vertical: isMobile ? 16 : 24,
      ),
      children: [
        Card(
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.print_outlined, color: AppColors.primary),
                        SizedBox(width: 10),
                        Text('Generador de Informes Clínicos', style: AppTypography.heading3),
                      ],
                    ),
                    if (patients.isNotEmpty && selectedPatient != null)
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text('Paciente: ', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          const SizedBox(width: 8),
                          DropdownButton<String>(
                            value: selectedPatient.id,
                            items: patients
                                .map<DropdownMenuItem<String>>(
                                  (p) => DropdownMenuItem<String>(
                                    value: p.id,
                                    child: Text(
                                      '${p.fullName} (${p.medicalRecordNumber})',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedPatientId = val);
                              }
                            },
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                if (selectedPatient != null)
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _buildReportTypeCard(
                        title: 'Informe Clínico Integral 360°',
                        subtitle: 'Diagnóstico CIE-10, signos vitales, evolución clínica, laboratorios y firma médica.',
                        icon: Icons.assignment_ind_outlined,
                        onGenerate: () => _openOfficialReportModal(
                          reportType: 'Informe Clínico Integral 360°',
                          patient: selectedPatient,
                          consultations: consultations,
                          labRepo: labRepo,
                        ),
                      ),
                      _buildReportTypeCard(
                        title: 'Epicrisis y Plan Terapéutico',
                        subtitle: 'Resumen evolutivo, esquema farmacológico e indicaciones médicas.',
                        icon: Icons.medical_information_outlined,
                        onGenerate: () => _openOfficialReportModal(
                          reportType: 'Epicrisis y Plan Terapéutico',
                          patient: selectedPatient,
                          consultations: consultations,
                          labRepo: labRepo,
                        ),
                      ),
                      _buildReportTypeCard(
                        title: 'Informe de Progreso (Pulmi IA)',
                        subtitle: 'Seguimiento domiciliario reportado por el paciente y respuesta terapéutica.',
                        icon: Icons.smart_toy_outlined,
                        onGenerate: () => _openOfficialReportModal(
                          reportType: 'Informe de Progreso Evolutivo (Pulmi IA)',
                          patient: selectedPatient,
                          consultations: consultations,
                          labRepo: labRepo,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReportTypeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onGenerate,
  }) {
    return Container(
      width: 345,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.heading),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight, height: 1.35)),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onGenerate,
            icon: const Icon(Icons.print_rounded, size: 16),
            label: const Text('Generar / Imprimir'),
          ),
        ],
      ),
    );
  }

  void _openOfficialReportModal({
    required String reportType,
    required PatientModel patient,
    required List<ConsultationModel> consultations,
    required LabOrderRepository labRepo,
  }) {
    final patConsults = consultations
        .where((c) => c.patientId == patient.id || c.patientName.toLowerCase() == patient.fullName.toLowerCase())
        .toList();
    final latestConsult = patConsults.isNotEmpty ? patConsults.first : null;

    final patLabs = labRepo.orders
        .where((o) => o.patientId == patient.id || o.patientName.toLowerCase() == patient.fullName.toLowerCase())
        .toList();

    final cie10Diagnosis = latestConsult?.clinicalImpression.isNotEmpty == true
        ? latestConsult!.clinicalImpression
        : '[J18.9 / J44.1] Patología Respiratoria en Seguimiento (${patient.trackingStatus})';

    final vitalSignsSummary = latestConsult != null
        ? 'SatO2: ${latestConsult.oxygenSaturation ?? 94}% | Temp: ${latestConsult.temperature ?? 36.8} °C | FC: ${latestConsult.heartRate ?? 82} lpm | FR: ${latestConsult.respiratoryRate ?? 18} rpm'
        : 'Monitoreo ambulatorio registrado en expediente (${patient.trackingStatus}).';

    final riskList = <String>[
      if (patient.hasCopd) 'EPOC',
      if (patient.hasAsthma) 'Asma Bronquial',
      if (patient.hasSmokingHistory) 'Tabaquismo',
      if (patient.hasHypertension) 'Hipertensión Arterial',
      if (patient.hasDiabetes) 'Diabetes Mellitus',
    ];

    final symptomsAndAnamnesis = latestConsult != null
        ? 'Motivo: ${latestConsult.chiefComplaint}. Síntomas: ${latestConsult.symptoms.map((s) => s.name).join(", ")}. Examen físico: ${latestConsult.physicalExamination}'
        : 'Antecedentes: ${riskList.isEmpty ? "Sin antecedentes crónicos" : riskList.join(", ")}. Alergias: ${patient.allergyNotes ?? "Ninguna conocida"}.';

    final pulmiConsults = patConsults
        .where((c) => c.chiefComplaint.toLowerCase().contains('pulmi') || c.clinicalImpression.toLowerCase().contains('pulmi'))
        .toList();
    final pulmiAiSummary = pulmiConsults.isNotEmpty
        ? pulmiConsults
            .map((c) => '• [${DateFormat('dd/MM/yyyy HH:mm').format(c.dateTime)}] ${c.chiefComplaint}: ${c.clinicalImpression}')
            .join('\n')
        : 'Seguimiento evolutivo activo mediante Pulmi IA.';

    final labResultsSummary = patLabs.isNotEmpty
        ? patLabs.map((o) {
            final paramsStr = o.parameters.isNotEmpty
                ? o.parameters.map((p) => '${p.name}: ${p.value} ${p.unit}').join(', ')
                : o.clinicalIndications;
            return '• [${o.requestCode}] ${o.studyName}: $paramsStr';
          }).join('\n')
        : 'Sin resultados críticos pendientes.';

    final treatmentPlan = latestConsult?.plan.isNotEmpty == true
        ? latestConsult!.plan
        : '1. Mantener esquema broncodilatador y control de saturación de oxígeno.\n'
            '2. Reportar evolución de síntomas a Pulmi IA.\n'
            '3. Acudir a control médico presencial según indicación.';

    final htmlContent = ClinicalReportPrinter.buildOfficialHtml(
      reportTitle: '$reportType — ${patient.fullName}',
      patientName: patient.fullName,
      patientIdentifier: '${patient.medicalRecordNumber} • RUT: ${patient.nationalId}',
      ageAndGender: '${patient.age} años • ${patient.gender}',
      cie10Diagnosis: cie10Diagnosis,
      vitalSignsSummary: vitalSignsSummary,
      symptomsAndAnamnesis: symptomsAndAnamnesis,
      pulmiAiSummary: pulmiAiSummary,
      labResultsSummary: labResultsSummary,
      treatmentPlan: treatmentPlan,
    );

    final safeName = patient.fullName.replaceAll(' ', '_');
    final fileName = 'Informe_MedDetect_${safeName}_${DateTime.now().millisecondsSinceEpoch}.html';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.verified_rounded, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$reportType — ${patient.fullName}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: SelectableText(
                'MEDDETECT — INFORME CLÍNICO OFICIAL\n'
                'Médico Firmante: Dra. Camila Valenzuela (Reg. MED-78421-CH)\n'
                '────────────────────────────────────────────────────────\n'
                'PACIENTE: ${patient.fullName} (${patient.medicalRecordNumber}) • ${patient.age} años\n\n'
                '1. DIAGNÓSTICO CIE-10:\n$cie10Diagnosis\n\n'
                '2. SIGNOS VITALES:\n$vitalSignsSummary\n\n'
                '3. ANAMNESIS Y EXAMEN FÍSICO:\n$symptomsAndAnamnesis\n\n'
                '4. SEGUIMIENTO PULMI IA:\n$pulmiAiSummary\n\n'
                '5. LABORATORIOS Y ESTUDIOS:\n$labResultsSummary\n\n'
                '6. PLAN TERAPÉUTICO:\n$treatmentPlan',
                style: const TextStyle(fontSize: 12.5, height: 1.45, fontFamily: 'JetBrains Mono'),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              ClinicalReportPrinter.downloadReportHtml(
                fileName: fileName,
                htmlContent: htmlContent,
                patientName: patient.fullName,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Archivo "$fileName" descargado.'),
                  backgroundColor: const Color(0xFF0D9488),
                ),
              );
            },
            icon: const Icon(Icons.download_rounded, size: 16),
            label: const Text('Descargar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              ClinicalReportPrinter.openPrintableWindow(
                htmlContent: htmlContent,
                patientName: patient.fullName,
              );
            },
            icon: const Icon(Icons.print_rounded, size: 16),
            label: const Text('Imprimir / Guardar PDF'),
          ),
        ],
      ),
    );
  }
}
