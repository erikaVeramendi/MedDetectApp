import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/services/clinical_report_printer.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';
import '../../voice_dictation/presentation/doctor_voice_service.dart';
import '../data/consultation_repository.dart';
import '../domain/consultation_model.dart';

class ConsultationListScreen extends StatefulWidget {
  const ConsultationListScreen({super.key});

  @override
  State<ConsultationListScreen> createState() => _ConsultationListScreenState();
}

class _ConsultationListScreenState extends State<ConsultationListScreen> {
  final ConsultationRepository _consultationRepo = ConsultationRepository();
  final PatientRepository _patientRepo = PatientRepository.instance;
  final TextEditingController _searchController = TextEditingController();

  ConsultationStatus? _selectedStatus;
  List<ConsultationModel> _consultations = [];
  List<PatientModel> _patients = [];

  @override
  void initState() {
    super.initState();
    _consultations = _consultationRepo.cachedConsultations;
    _patients = _patientRepo.cachedPatients;
    _patientRepo.addListener(_onPatientsUpdated);
    _syncData();
  }

  @override
  void dispose() {
    _patientRepo.removeListener(_onPatientsUpdated);
    _searchController.dispose();
    super.dispose();
  }

  void _onPatientsUpdated() {
    if (!mounted) return;
    setState(() {
      _patients = _patientRepo.cachedPatients;
    });
  }

  Future<void> _syncData() async {
    await _patientRepo.getPatients();
    final list = await _consultationRepo.getConsultations(
      statusFilter: _selectedStatus,
      searchQuery: _searchController.text,
    );
    if (mounted) {
      setState(() {
        _patients = _patientRepo.cachedPatients;
        _consultations = list;
      });
    }
  }

  void _applyFilters() async {
    final list = await _consultationRepo.getConsultations(
      statusFilter: _selectedStatus,
      searchQuery: _searchController.text,
    );
    if (mounted) {
      setState(() => _consultations = list);
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // Pacientes que tienen atención o seguimiento el día de hoy (arriba)
    final todayPatients = _patients.where((p) {
      final hasTodayConsult = _consultations.any(
        (c) => (c.patientId == p.id || c.patientName.toLowerCase().contains(p.firstName.toLowerCase())) &&
            _isSameDay(c.dateTime, now),
      );
      final hasTodayDate = p.lastConsultationDate != null && _isSameDay(p.lastConsultationDate!, now);
      return hasTodayConsult || hasTodayDate;
    }).toList();

    // Filtrar pacientes según búsqueda o estado de sus consultas
    final query = _searchController.text.trim().toLowerCase();
    final filteredPatients = _patients.where((p) {
      final pConsults = _consultationsForPatient(p);
      if (_selectedStatus != null && pConsults.isEmpty) {
        return false;
      }
      if (query.isEmpty) return true;
      final matchesPatient = p.fullName.toLowerCase().contains(query) ||
          p.nationalId.toLowerCase().contains(query) ||
          p.medicalRecordNumber.toLowerCase().contains(query);
      return matchesPatient || pConsults.isNotEmpty;
    }).toList();

    return AppScaffold(
      currentRoute: '/consultations',
      title: 'Consultas Médicas por Paciente',
      subtitle: 'Pacientes citados hoy arriba y expediente de consultas agrupado por cada paciente',
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            final voice = context.read<DoctorVoiceService>();
            voice.openPanel();
            voice.processDoctorCommand('¿Qué pacientes y alertas tengo hoy en consulta?');
          },
          icon: const Icon(Icons.record_voice_over_rounded, size: 16),
          label: const Text('Resumen del Día por Voz'),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          onPressed: () => context.go('/consultation/new'),
          icon: const Icon(Icons.add_task_rounded, size: 16),
          label: const Text('Nueva Consulta'),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // ===================================================================
          // SECCIÓN 1 (ARRIBA): PACIENTES DEL DÍA DE HOY
          // ===================================================================
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E3A5F), Color(0xFF2E4057)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppColors.heading.withValues(alpha: 0.14),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.aqua.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.today_rounded, color: AppColors.aqua, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PACIENTES DEL DÍA DE HOY (${DateFormat('dd/MM/yyyy').format(now)}) — ${todayPatients.length} EN AGENDA',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const Text(
                            'Seleccione un paciente del día para iniciar/continuar su consulta, escuchar toda su información por voz o ver sus estudios y laboratorios',
                            style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (todayPatients.isEmpty)
                  const Text(
                    'No hay pacientes programados para el día de hoy.',
                    style: TextStyle(color: Colors.white70),
                  )
                else
                  Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: todayPatients.map((p) {
                      final pConsults = _consultationsForPatient(p);
                      final latestConsult = pConsults.isNotEmpty ? pConsults.first : null;
                      final isAlert = p.trackingStatus.toLowerCase().contains('alerta');

                      return ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isAlert ? AppColors.critical : AppColors.border,
                              width: isAlert ? 1.8 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: isAlert ? AppColors.criticalSubtle : AppColors.primarySubtle,
                                    child: Text(
                                      p.firstName.isNotEmpty ? p.firstName[0] : 'P',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: isAlert ? AppColors.critical : AppColors.primaryDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.fullName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                            color: AppColors.heading,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          '${p.age} años • RUT: ${p.nationalId} • ${p.medicalRecordNumber}',
                                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondaryLight),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  ClinicalBadge(
                                    label: isAlert ? 'PRIORIDAD ALTA' : 'AGENDA HOY',
                                    type: isAlert ? ClinicalBadgeType.urgent : ClinicalBadgeType.warning,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      latestConsult != null
                                          ? 'Motivo hoy: ${latestConsult.chiefComplaint}'
                                          : 'Actividad hoy: ${p.lastClinicalActivity ?? p.trackingStatus}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.heading,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (latestConsult != null) ...[
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 4,
                                        children: [
                                          if (latestConsult.oxygenSaturation != null)
                                            Text(
                                              'SatO2: ${latestConsult.oxygenSaturation}%',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: latestConsult.oxygenSaturation! < 92
                                                    ? AppColors.critical
                                                    : AppColors.primary,
                                              ),
                                            ),
                                          if (latestConsult.temperature != null)
                                            Text(
                                              'Temp: ${latestConsult.temperature}°C',
                                              style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondaryLight),
                                            ),
                                          if (latestConsult.heartRate != null)
                                            Text(
                                              'FC: ${latestConsult.heartRate} lpm',
                                              style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondaryLight),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      context.read<DoctorVoiceService>().setActivePatient(p);
                                      context.go('/consultation/new');
                                    },
                                    icon: const Icon(Icons.play_arrow_rounded, size: 16),
                                    label: const Text('Atender Ahora', style: TextStyle(fontSize: 12)),
                                    style: ElevatedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      context.read<DoctorVoiceService>().setActivePatient(p);
                                      context.go('/patients/${p.id}');
                                    },
                                    icon: const Icon(Icons.folder_special_outlined, size: 15),
                                    label: const Text('Toda su Info 360°', style: TextStyle(fontSize: 12)),
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Escuchar toda la info por voz',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.volume_up_rounded, color: AppColors.primary, size: 18),
                                    onPressed: () {
                                      final voice = context.read<DoctorVoiceService>();
                                      voice.setActivePatient(p);
                                      voice.openPanel();
                                      voice.processDoctorCommand('Dime toda la información de ${p.fullName}');
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ===================================================================
          // BUSCADOR Y FILTROS DE CONSULTAS POR PACIENTE
          // ===================================================================
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Filtrar por nombre de paciente, RUT, motivo de consulta o diagnóstico...',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            isDense: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onChanged: (_) => _applyFilters(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (_selectedStatus != null || _searchController.text.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _selectedStatus = null;
                              _searchController.clear();
                            });
                            _applyFilters();
                          },
                          icon: const Icon(Icons.clear_all, size: 16),
                          label: const Text('Limpiar'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildFilterChip('Todos los Pacientes (${_patients.length})', null),
                      _buildFilterChip('En curso', ConsultationStatus.inProgress),
                      _buildFilterChip('Borrador', ConsultationStatus.draft),
                      _buildFilterChip('Pendiente de revisión', ConsultationStatus.pendingReview),
                      _buildFilterChip('Finalizada', ConsultationStatus.finalized),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // ===================================================================
          // SECCIÓN 2: CONSULTAS AGRUPADAS POR CADA PACIENTE
          // ===================================================================
          if (filteredPatients.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                  child: Text('No se encontraron pacientes o consultas con los filtros seleccionados'),
                ),
              ),
            )
          else
            ...filteredPatients.map((patient) {
              final patientConsultations = _consultationsForPatient(patient);
              return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: _buildPatientConsultationsCard(patient, patientConsultations),
              );
            }),
        ],
      ),
    );
  }

  List<ConsultationModel> _consultationsForPatient(PatientModel patient) {
    final first = patient.firstName.toLowerCase();
    return _consultations.where((c) {
      return c.patientId == patient.id || c.patientName.toLowerCase().contains(first);
    }).toList();
  }

  Widget _buildPatientConsultationsCard(
    PatientModel patient,
    List<ConsultationModel> consultations,
  ) {
    final riskTags = <String>[
      if (patient.hasCopd) 'EPOC',
      if (patient.hasAsthma) 'Asma',
      if (patient.hasSmokingHistory) 'Tabaquismo',
      if (patient.hasHypertension) 'HTA',
      if (patient.hasDiabetes) 'Diabetes',
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWideCard = constraints.maxWidth >= 820;

        final headerButtons = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () {
                context.read<DoctorVoiceService>().setActivePatient(patient);
                context.go('/patients/${patient.id}');
              },
              icon: const Icon(Icons.folder_shared_outlined, size: 15),
              label: Text(isWideCard ? 'Expediente 360° (Estudios, Imágenes y Labs)' : 'Expediente 360°'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                context.read<DoctorVoiceService>().setActivePatient(patient);
                context.go('/consultation/new');
              },
              icon: const Icon(Icons.add_circle_outline, size: 15),
              label: const Text('Nueva Consulta'),
            ),
          ],
        );

        final headerInfo = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  patient.fullName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.heading,
                  ),
                ),
                ClinicalBadge(
                  label: patient.medicalRecordNumber,
                  type: ClinicalBadgeType.neutral,
                ),
                ClinicalBadge(
                  label: '${consultations.length} consulta(s)',
                  type: ClinicalBadgeType.info,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Edad: ${patient.age} años • RUT: ${patient.nationalId} • Estado: ${patient.trackingStatus}'
              '${riskTags.isNotEmpty ? " • Antecedentes: ${riskTags.join(", ")}" : ""}',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
            ),
          ],
        );

        return Card(
          child: Padding(
            padding: EdgeInsets.all(isWideCard ? 20 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Cabecera del Paciente
                if (isWideCard)
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.primarySubtle,
                        child: Text(
                          patient.firstName.isNotEmpty ? patient.firstName[0] : 'P',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: headerInfo),
                      const SizedBox(width: 12),
                      headerButtons,
                    ],
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: AppColors.primarySubtle,
                            child: Text(
                              patient.firstName.isNotEmpty ? patient.firstName[0] : 'P',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: headerInfo),
                        ],
                      ),
                      const SizedBox(height: 10),
                      headerButtons,
                    ],
                  ),

                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 12),

                // Lista de Consultas que tiene este paciente
                if (consultations.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.info_outline, size: 16, color: AppColors.textSecondaryLight),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Este paciente aún no registra consultas previas. Puede iniciar su primera consulta médica.',
                                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () {
                            context.read<DoctorVoiceService>().setActivePatient(patient);
                            context.go('/consultation/new');
                          },
                          icon: const Icon(Icons.play_arrow, size: 16),
                          label: const Text('Iniciar Primera Consulta'),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: consultations.map((c) {
                      final formattedDate = DateFormat('dd/MM/yyyy • HH:mm').format(c.dateTime);

                      final itemActions = Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () {
                              final htmlContent = ClinicalReportPrinter.buildOfficialHtml(
                                reportTitle: 'Acta de Consulta Médica ($formattedDate) — ${patient.fullName}',
                                patientName: patient.fullName,
                                patientIdentifier: '${patient.medicalRecordNumber} • ${patient.nationalId}',
                                ageAndGender: '${patient.age} años • ${patient.gender}',
                                cie10Diagnosis: c.clinicalImpression.isNotEmpty
                                    ? c.clinicalImpression
                                    : 'Evaluación respiratoria en curso',
                                vitalSignsSummary:
                                    'SatO2: ${c.oxygenSaturation ?? 94}% | Temp: ${c.temperature ?? 36.8} °C | FC: ${c.heartRate ?? 82} lpm | FR: ${c.respiratoryRate ?? 18} rpm',
                                symptomsAndAnamnesis: 'Motivo: ${c.chiefComplaint}. Examen físico: ${c.physicalExamination}',
                                pulmiAiSummary: c.chiefComplaint.toLowerCase().contains('pulmi')
                                    ? c.clinicalImpression
                                    : 'Sincronizado con el seguimiento longitudinal de Pulmi IA.',
                                labResultsSummary: c.requiresXRay
                                    ? 'Radiografía de Tórax PA/AP y biomarcadores respiratorios asociados.'
                                    : 'Seguimiento clínico ambulatorio.',
                                treatmentPlan: c.plan.isNotEmpty
                                    ? c.plan
                                    : 'Continuar esquema terapéutico prescrito.',
                              );
                              ClinicalReportPrinter.openPrintableWindow(
                                htmlContent: htmlContent,
                                patientName: patient.fullName,
                              );
                            },
                            icon: const Icon(Icons.print_rounded, size: 15),
                            label: const Text('Imprimir / PDF'),
                          ),
                          ElevatedButton.icon(
                            onPressed: () {
                              context.read<DoctorVoiceService>().setActivePatient(patient);
                              context.go('/consultation/new', extra: c);
                            },
                            icon: Icon(
                              c.status == ConsultationStatus.finalized ? Icons.visibility : Icons.edit_note,
                              size: 16,
                            ),
                            label: Text(
                              c.status == ConsultationStatus.finalized ? 'Ver Consulta' : 'Continuar',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  c.status == ConsultationStatus.finalized ? AppColors.surfaceBlue : AppColors.primary,
                              foregroundColor:
                                  c.status == ConsultationStatus.finalized ? AppColors.primary : Colors.white,
                            ),
                          ),
                        ],
                      );

                      final itemInfo = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Consulta del $formattedDate',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: AppColors.heading,
                                ),
                              ),
                              _buildStatusBadge(c.status),
                              if (c.requiresXRay)
                                const ClinicalBadge(
                                  label: 'RX TÓRAX ASOCIADA',
                                  type: ClinicalBadgeType.info,
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Motivo: ${c.chiefComplaint}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.heading,
                            ),
                          ),
                          if (c.clinicalImpression.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Impresión Diagnóstica: ${c.clinicalImpression}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 14,
                            runSpacing: 4,
                            children: [
                              if (c.oxygenSaturation != null)
                                Text(
                                  'SatO2: ${c.oxygenSaturation}%',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: c.oxygenSaturation! < 92 ? AppColors.critical : AppColors.primary,
                                  ),
                                ),
                              if (c.temperature != null)
                                Text(
                                  'Temp: ${c.temperature} °C',
                                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondaryLight),
                                ),
                              if (c.heartRate != null)
                                Text(
                                  'FC: ${c.heartRate} lpm',
                                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondaryLight),
                                ),
                              if (c.respiratoryRate != null)
                                Text(
                                  'FR: ${c.respiratoryRate} rpm',
                                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondaryLight),
                                ),
                              Text(
                                'Médico: ${c.doctorName}',
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textMutedLight),
                              ),
                            ],
                          ),
                        ],
                      );

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: isWideCard
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.assignment_turned_in_rounded,
                                    color: _statusColor(c.status),
                                    size: 22,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(child: itemInfo),
                                  const SizedBox(width: 12),
                                  itemActions,
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.assignment_turned_in_rounded,
                                        color: _statusColor(c.status),
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(child: itemInfo),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  itemActions,
                                ],
                              ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFilterChip(String label, ConsultationStatus? status) {
    final isSelected = _selectedStatus == status;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() => _selectedStatus = status);
        _applyFilters();
      },
    );
  }

  Widget _buildStatusBadge(ConsultationStatus status) {
    ClinicalBadgeType type;
    switch (status) {
      case ConsultationStatus.draft:
        type = ClinicalBadgeType.neutral;
        break;
      case ConsultationStatus.inProgress:
        type = ClinicalBadgeType.warning;
        break;
      case ConsultationStatus.pendingReview:
        type = ClinicalBadgeType.urgent;
        break;
      case ConsultationStatus.finalized:
        type = ClinicalBadgeType.success;
        break;
    }
    return ClinicalBadge(label: status.displayName.toUpperCase(), type: type);
  }

  Color _statusColor(ConsultationStatus status) {
    switch (status) {
      case ConsultationStatus.draft:
        return Colors.grey;
      case ConsultationStatus.inProgress:
        return AppColors.warning;
      case ConsultationStatus.pendingReview:
        return AppColors.critical;
      case ConsultationStatus.finalized:
        return const Color(0xFF2B9348);
    }
  }
}
