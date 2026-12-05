import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/voice/global_voice_controller.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../consultation/data/consultation_repository.dart';
import '../../consultation/domain/consultation_model.dart';
import '../../laboratories/data/lab_order_repository.dart';
import '../../laboratories/domain/lab_order_model.dart';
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
  final _repository = PatientRepository();
  final _consultationRepository = ConsultationRepository();
  PatientModel? _patient;
  List<ConsultationModel> _consultations = [];
  List<MedicalStudyItem> _studies = [];
  List<LabStudyOrder> _labOrders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // 8 unified clinical sections
    _tabController = TabController(length: 8, vsync: this);
    _loadPatient();
  }

  void _loadPatient() async {
    final patient = await _repository.getPatientById(widget.patientId);
    final allConsultations = await _consultationRepository.getConsultations();
    final studies = await MedicalStudyRepository.instance.fetchStudies(patientId: widget.patientId);
    await LabOrderRepository.instance.syncFromBackend();

    final patientConsultations = allConsultations.where((c) {
      if (c.patientId == widget.patientId) return true;
      if (patient != null && c.patientName.toLowerCase().contains(patient.fullName.toLowerCase())) {
        return true;
      }
      return false;
    }).toList();

    final patientStudies = studies.where((s) {
      if (s.patientId == widget.patientId) return true;
      if (patient != null && s.patientName.toLowerCase().contains(patient.fullName.toLowerCase())) {
        return true;
      }
      return false;
    }).toList();

    final patientLabs = LabOrderRepository.instance.getOrdersByPatient(
      widget.patientId,
      patientName: patient?.fullName,
    );

    if (mounted) {
      setState(() {
        _patient = patient;
        _consultations = patientConsultations;
        _studies = patientStudies;
        _labOrders = patientLabs;
        _isLoading = false;
      });
      if (patient != null) {
        context.read<DoctorVoiceService>().setActivePatient(patient);
        context.read<GlobalVoiceController>().setActiveDoctorPatientId(patient.id);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AppScaffold(
        currentRoute: '/patients',
        title: 'Cargando Ficha Clínica...',
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final p = _patient!;

    return AppScaffold(
      currentRoute: '/patients',
      title: 'Ficha Integral 360° — ${p.fullName}',
      subtitle: 'Historia: ${p.medicalRecordNumber} • RUT: ${p.nationalId} • ${p.age} años',
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            context.read<DoctorVoiceService>().processDoctorCommand('Léeme el resumen de evolución de la paciente ${p.fullName}');
          },
          icon: const Icon(Icons.record_voice_over, size: 16),
          label: const Text('Pedir Resumen de Evolución por Voz'),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: () => context.go('/studies'),
          icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
          label: const Text('Incorporar Estudio'),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          onPressed: () {
            context.read<DoctorVoiceService>().setActivePatient(p);
            context.go('/consultation/new');
          },
          icon: const Icon(Icons.add_task_rounded, size: 16),
          label: const Text('Iniciar Consulta'),
        ),
      ],
      body: Column(
        children: [
          // Patient Summary Header Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.primarySubtle,
                  child: Text(
                    p.firstName[0],
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(p.fullName, style: AppTypography.heading2, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          const SizedBox(width: 10),
                          ClinicalBadge(label: p.medicalRecordNumber, type: ClinicalBadgeType.neutral),
                          const SizedBox(width: 6),
                          ClinicalBadge(label: p.trackingStatus.toUpperCase(), type: ClinicalBadgeType.warning),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'RUT: ${p.nationalId} • F. Nac: ${DateFormat('dd/MM/yyyy').format(p.birthDate)} (${p.age} años) • Sexo: ${p.gender} • Teléfono: ${p.phone}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 8 Unified Clinical Tabs
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondaryLight,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(icon: Icon(Icons.person_outline, size: 16), text: '1. Información General'),
                Tab(icon: Icon(Icons.medical_information_outlined, size: 16), text: '2. Antecedentes'),
                Tab(icon: Icon(Icons.event_note, size: 16), text: '3. Consultas'),
                Tab(icon: Icon(Icons.air_rounded, size: 16), text: '4. Síntomas & Evolución'),
                Tab(icon: Icon(Icons.photo_library_outlined, size: 16), text: '5. Estudios e Imágenes'),
                Tab(icon: Icon(Icons.biotech, size: 16), text: '6. Laboratorios & Documentos'),
                Tab(icon: Icon(Icons.auto_awesome_outlined, size: 16), text: '7. Resultados IA & CAM'),
                Tab(icon: Icon(Icons.history_outlined, size: 16), text: '8. Historial & Trazabilidad'),
              ],
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildGeneralInfoTab(p),
                _buildAntecedentsTab(p),
                _buildConsultationsTab(),
                _buildSymptomsEvolutionTab(),
                _buildStudiesTab(),
                _buildLaboratoriesTab(),
                _buildAiResultsTab(),
                _buildAuditHistoryTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneralInfoTab(PatientModel p) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Datos Demográficos & Contacto', style: AppTypography.heading3),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildInfoTile('Código Interno', p.medicalRecordNumber),
                    _buildInfoTile('RUT / DNI', p.nationalId),
                    _buildInfoTile('Fecha de Nacimiento', DateFormat('dd/MM/yyyy').format(p.birthDate)),
                    _buildInfoTile('Edad Actual', '${p.age} años'),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildInfoTile('Teléfono de Contacto', p.phone),
                    _buildInfoTile('Correo Electrónico', p.email),
                    _buildInfoTile('Domicilio Registrado', p.address),
                    _buildInfoTile('Estado de Cobertura', 'Fonasa Tramo B • Centro de Salud Familiar'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAntecedentsTab(PatientModel p) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Factores de Riesgo y Antecedentes Respiratorios', style: AppTypography.heading3),
                const SizedBox(height: 8),
                const Text('Antecedentes confirmados en entrevista clínica:', style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildInfoTile('Tabaquismo Activo', p.hasSmokingHistory ? 'Sí (IPA 15 paquetes-año)' : 'No fumador'),
                    _buildInfoTile('EPOC / Asma', p.hasCopd ? 'EPOC moderada (GOLD 2)' : (p.hasAsthma ? 'Asma crónica' : 'Sin antecedentes')),
                    _buildInfoTile('Exposición Ocupacional', p.occupationalExposure ?? 'Sin exposición informada'),
                    _buildInfoTile('Alergias Medicamentosas', p.allergyNotes ?? 'Ninguna conocida'),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildInfoTile('Hipertensión Arterial', p.hasHypertension ? 'Sí (Enalapril 20mg)' : 'No'),
                    _buildInfoTile('Diabetes Mellitus', p.hasDiabetes ? 'Sí (Metformina 850mg)' : 'No'),
                    _buildInfoTile('Vacunación Respiratoria', 'Influenza 2026: Al día • Neumocócica: Al día'),
                    _buildInfoTile('Procedencia del Registro', '[Profesional] Entrevista médica de ingreso'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConsultationsTab() {
    final p = _patient!;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Consultas Médicas Registradas (${_consultations.length})', style: AppTypography.heading3),
            ElevatedButton.icon(
              onPressed: () {
                context.read<DoctorVoiceService>().setActivePatient(p);
                context.go('/consultation/new');
              },
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Nueva Consulta'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_consultations.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No existen consultas registradas para este paciente en PostgreSQL.',
                style: TextStyle(color: AppColors.textSecondaryLight),
              ),
            ),
          )
        else
          ..._consultations.map((c) {
            final dateStr = DateFormat('dd/MM/yyyy HH:mm').format(c.dateTime);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(18),
                  leading: const Icon(Icons.event_note, color: AppColors.primary, size: 28),
                  title: Text(
                    '${c.chiefComplaint} — ${c.clinicalImpression}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Fecha: $dateStr • SatO2: ${c.oxygenSaturation ?? "--"}% • Temp: ${c.temperature ?? "--"}°C • FC: ${c.heartRate ?? "--"} lpm',
                  ),
                  trailing: ElevatedButton(
                    onPressed: () => context.go('/consultation/new', extra: c),
                    child: const Text('Abrir Consulta'),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildSymptomsEvolutionTab() {
    final p = _patient!;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Evolución Clínica y Signos Vitales — ${p.fullName}', style: AppTypography.heading3),
                const SizedBox(height: 8),
                Text(
                  'Estado de seguimiento actual: ${p.trackingStatus}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary),
                ),
                const SizedBox(height: 14),
                if (_consultations.isEmpty)
                  _buildEvolutionRow(
                    DateFormat('dd/MM/yyyy').format(p.createdAt),
                    'Ingreso al padrón respiratorio (${p.trackingStatus}). Sin episodios agudos registrados.',
                  )
                else
                  ..._consultations.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final c = entry.value;
                    final dateLabel = DateFormat('dd/MM/yyyy HH:mm').format(c.dateTime);
                    final summary =
                        '${c.symptomHistory.isNotEmpty ? c.symptomHistory : c.chiefComplaint} '
                        '(SatO2: ${c.oxygenSaturation ?? "--"}%, Temp: ${c.temperature ?? "--"}°C, Disnea mMRC: ${c.dyspneaGrade ?? 0}).';
                    return Column(
                      children: [
                        if (idx > 0) const Divider(),
                        _buildEvolutionRow(dateLabel, summary),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudiesTab() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Estudios de Imagen Torácica Incorporados (${_studies.length})', style: AppTypography.heading3),
                    ElevatedButton.icon(
                      onPressed: () => context.go('/studies'),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Subir Nuevo Estudio'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_studies.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No hay estudios radiográficos asociados a este paciente todavía.',
                      style: TextStyle(color: AppColors.textSecondaryLight),
                    ),
                  )
                else
                  ..._studies.map((s) {
                    final dateStr = DateFormat('dd/MM/yyyy HH:mm').format(s.acquiredAt);
                    final shaShort = s.sha256.length > 16 ? '${s.sha256.substring(0, 16)}...' : s.sha256;
                    return Column(
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.image, size: 36, color: AppColors.primary),
                          title: Text(
                            'Radiografía de Tórax ${s.projection} — ${s.predictedClass ?? s.qualityStatus}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Fecha: $dateStr • Formato: ${s.format} • SHA-256: $shaShort • Estado: ${s.status}',
                          ),
                          trailing: OutlinedButton(
                            onPressed: () => context.go('/ai-analysis', extra: s),
                            child: const Text('Ver en IA / Grad-CAM'),
                          ),
                        ),
                        const Divider(height: 1),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLaboratoriesTab() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Resultados de Laboratorio Complementarios (${_labOrders.length})', style: AppTypography.heading3),
                    ElevatedButton.icon(
                      onPressed: () => context.go('/laboratories'),
                      icon: const Icon(Icons.biotech, size: 16),
                      label: const Text('Ir a Laboratorios'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_labOrders.isEmpty)
                  const Text(
                    'Sin órdenes de laboratorio registradas para este paciente.',
                    style: TextStyle(color: AppColors.textSecondaryLight),
                  )
                else
                  ..._labOrders.map((o) {
                    final paramsSummary = o.parameters.isEmpty
                        ? o.clinicalIndications
                        : o.parameters.map((p) => '${p.name}: ${p.value} ${p.unit}').join(' • ');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.science_outlined, color: AppColors.primary),
                        title: Text(
                          '${o.studyName} (${o.requestCode})',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Categoría: ${o.testCategory} • Estado: ${o.status.label}\n$paramsSummary',
                        ),
                        isThreeLine: true,
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAiResultsTab() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome, color: AppColors.primary),
                    const SizedBox(width: 8),
                    const Text('Inferencia Respiratoria & Grad-CAM', style: AppTypography.heading3),
                    const Spacer(),
                    ClinicalBadge(
                      label: _studies.any((s) => s.doctorValidated)
                          ? 'CONVALIDADO POR ESPECIALISTA'
                          : (_studies.isNotEmpty ? 'CONVALIDACIÓN PENDIENTE' : 'SIN INFERENCIAS'),
                      type: _studies.any((s) => s.doctorValidated)
                          ? ClinicalBadgeType.success
                          : ClinicalBadgeType.warning,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_studies.isEmpty)
                  const Text(
                    'Aún no se han ejecutado inferencias de IA para este paciente. Suba una radiografía en la sección de análisis IA.',
                    style: TextStyle(color: AppColors.textSecondaryLight),
                  )
                else
                  ..._studies.map((s) {
                    final conf = ((s.confidence ?? 0.0) * 100).toStringAsFixed(1);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Estudio ${s.id} (${DateFormat('dd/MM/yyyy').format(s.acquiredAt)}): '
                            '${s.predictedClass ?? "Normal / En evaluación"} ($conf%)',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                          ),
                          if (s.clinicalReport != null && s.clinicalReport!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              s.clinicalReport!,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ],
                          const SizedBox(height: 8),
                          ElevatedButton.icon(
                            onPressed: () => context.go('/ai-analysis', extra: s),
                            icon: const Icon(Icons.visibility, size: 16),
                            label: const Text('Revisar Mapa de Calor y Firmar Dictamen'),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAuditHistoryTab() {
    final p = _patient!;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Historial de Actividad & Trazabilidad Inmutable', style: AppTypography.heading3),
                const SizedBox(height: 14),
                _buildAuditRow(
                  'Alta y registro de ficha clínica (${p.medicalRecordNumber})',
                  'Admisión Clínica',
                  DateFormat('dd/MM/yyyy').format(p.createdAt),
                  '[Profesional]',
                ),
                ..._consultations.map(
                  (c) => _buildAuditRow(
                    'Consulta médica: ${c.chiefComplaint}',
                    'Dra. Camila Valenzuela',
                    DateFormat('dd/MM/yyyy HH:mm').format(c.dateTime),
                    '[Profesional]',
                  ),
                ),
                ..._studies.map(
                  (s) => _buildAuditRow(
                    'Inferencia IA & Grad-CAM (${s.predictedClass ?? s.projection})',
                    'Motor Resp-IA :8001',
                    DateFormat('dd/MM/yyyy HH:mm').format(s.acquiredAt),
                    '[Modelo IA]',
                  ),
                ),
                ..._labOrders.map(
                  (o) => _buildAuditRow(
                    'Orden de laboratorio ${o.requestCode}: ${o.studyName}',
                    o.requestingDoctor,
                    DateFormat('dd/MM/yyyy HH:mm').format(o.requestDate),
                    '[Laboratorio]',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoTile(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondaryLight)),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.heading)),
        ],
      ),
    );
  }

  Widget _buildEvolutionRow(String time, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 140, child: Text(time, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  Widget _buildAuditRow(String action, String user, String time, String origin) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: AppColors.surfaceBlue, borderRadius: BorderRadius.circular(4)),
            child: Text(origin, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primary)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text('$action por $user', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
          Text(time, style: const TextStyle(fontSize: 11, color: AppColors.textSecondaryLight)),
        ],
      ),
    );
  }
}
