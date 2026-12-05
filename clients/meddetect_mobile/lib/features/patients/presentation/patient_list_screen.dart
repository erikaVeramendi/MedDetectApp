import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../voice_dictation/presentation/doctor_voice_service.dart';
import '../data/patient_repository.dart';
import '../domain/patient_model.dart';

class PatientListScreen extends StatefulWidget {
  const PatientListScreen({super.key});

  @override
  State<PatientListScreen> createState() => _PatientListScreenState();
}

class _PatientListScreenState extends State<PatientListScreen> {
  final PatientRepository _repository = PatientRepository.instance;
  final TextEditingController _searchController = TextEditingController();
  List<PatientModel> _patients = [];
  String _selectedFilter = 'all'; // 'all', 'alert', 'copd_asthma', 'today'

  @override
  void initState() {
    super.initState();
    _patients = _repository.cachedPatients;
    _repository.addListener(_onRepositoryChanged);
    _syncPatientsFromPostgres();
  }

  @override
  void dispose() {
    _repository.removeListener(_onRepositoryChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onRepositoryChanged() {
    if (!mounted) return;
    _applyLocalFilters();
  }

  Future<void> _syncPatientsFromPostgres() async {
    await _repository.getPatients();
    if (mounted) {
      _applyLocalFilters();
    }
  }

  void _applyLocalFilters() {
    var list = _repository.filterLocal(query: _searchController.text);
    if (_selectedFilter == 'alert') {
      list = list.where((p) => p.trackingStatus.toLowerCase().contains('alerta')).toList();
    } else if (_selectedFilter == 'copd_asthma') {
      list = list.where((p) => p.hasCopd || p.hasAsthma).toList();
    } else if (_selectedFilter == 'today') {
      final now = DateTime.now();
      list = list.where((p) {
        final d = p.lastConsultationDate;
        return d != null && d.year == now.year && d.month == now.month && d.day == now.day;
      }).toList();
    }
    setState(() {
      _patients = list;
    });
  }

  Future<void> _showPatientCrudDialog({PatientModel? existing}) async {
    final isEditing = existing != null;
    final firstNameCtrl = TextEditingController(text: existing?.firstName ?? '');
    final lastNameCtrl = TextEditingController(text: existing?.lastName ?? '');
    final rutCtrl = TextEditingController(text: existing?.nationalId ?? '');
    final mrnCtrl = TextEditingController(
      text: existing?.medicalRecordNumber ??
          'HC-2026-${(100 + _repository.cachedPatients.length + 1).toString().padLeft(4, '0')}',
    );
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '+56 9 ');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? 'Santiago, Chile');
    final allergyCtrl = TextEditingController(text: existing?.allergyNotes ?? '');
    final exposureCtrl = TextEditingController(text: existing?.occupationalExposure ?? '');

    DateTime selectedBirthDate = existing?.birthDate ?? DateTime(1975, 5, 15);
    String selectedGender = existing?.gender ?? 'Femenino';
    String selectedTracking = existing?.trackingStatus ?? 'En seguimiento activo';
    bool hasSmoking = existing?.hasSmokingHistory ?? false;
    bool hasCopd = existing?.hasCopd ?? false;
    bool hasAsthma = existing?.hasAsthma ?? false;
    bool hasHypertension = existing?.hasHypertension ?? false;
    bool hasDiabetes = existing?.hasDiabetes ?? false;

    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceBlue,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      isEditing ? Icons.edit_note_rounded : Icons.person_add_alt_1_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEditing ? 'Editar Paciente (${existing.fullName})' : 'Crear Nuevo Paciente (CRUD PostgreSQL)',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const Text(
                          'Sincronización directa con tabla patients en PostgreSQL',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondaryLight),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 640,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '1. IDENTIFICACIÓN Y DATOS DEMOGRÁFICOS',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.primary),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: firstNameCtrl,
                                decoration: const InputDecoration(labelText: 'Nombres *', isDense: true),
                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: lastNameCtrl,
                                decoration: const InputDecoration(labelText: 'Apellidos *', isDense: true),
                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: rutCtrl,
                                decoration: const InputDecoration(labelText: 'RUT / DNI *', hintText: '15.234.567-8', isDense: true),
                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: mrnCtrl,
                                decoration: const InputDecoration(labelText: 'N° Ficha Clínica (MRN)', isDense: true),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: ['Femenino', 'Masculino', 'Otro'].contains(selectedGender)
                                    ? selectedGender
                                    : 'Femenino',
                                decoration: const InputDecoration(labelText: 'Sexo Biológico', isDense: true),
                                items: const [
                                  DropdownMenuItem(value: 'Femenino', child: Text('Femenino')),
                                  DropdownMenuItem(value: 'Masculino', child: Text('Masculino')),
                                  DropdownMenuItem(value: 'Otro', child: Text('Otro')),
                                ],
                                onChanged: (val) {
                                  if (val != null) setModalState(() => selectedGender = val);
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: ctx,
                                    initialDate: selectedBirthDate,
                                    firstDate: DateTime(1920),
                                    lastDate: DateTime.now(),
                                  );
                                  if (picked != null) {
                                    setModalState(() => selectedBirthDate = picked);
                                  }
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Fecha de Nacimiento',
                                    isDense: true,
                                    suffixIcon: Icon(Icons.calendar_today, size: 16),
                                  ),
                                  child: Text(DateFormat('dd/MM/yyyy').format(selectedBirthDate)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: phoneCtrl,
                                decoration: const InputDecoration(labelText: 'Teléfono de Contacto', isDense: true),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: emailCtrl,
                                decoration: const InputDecoration(labelText: 'Correo Electrónico', isDense: true),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: addressCtrl,
                                decoration: const InputDecoration(labelText: 'Dirección / Comuna', isDense: true),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: [
                                  'En seguimiento activo',
                                  'Estable compensado',
                                  'Alerta respiratoria (SatO2 < 90%)',
                                  'Alerta prioritaria (TEP)',
                                  'Alta médica',
                                ].contains(selectedTracking)
                                    ? selectedTracking
                                    : 'En seguimiento activo',
                                decoration: const InputDecoration(labelText: 'Estado Clínico Actual', isDense: true),
                                items: const [
                                  DropdownMenuItem(value: 'En seguimiento activo', child: Text('En seguimiento activo')),
                                  DropdownMenuItem(value: 'Estable compensado', child: Text('Estable compensado')),
                                  DropdownMenuItem(value: 'Alerta respiratoria (SatO2 < 90%)', child: Text('Alerta respiratoria')),
                                  DropdownMenuItem(value: 'Alerta prioritaria (TEP)', child: Text('Alerta prioritaria (TEP)')),
                                  DropdownMenuItem(value: 'Alta médica', child: Text('Alta médica')),
                                ],
                                onChanged: (val) {
                                  if (val != null) setModalState(() => selectedTracking = val);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const Divider(height: 1),
                        const SizedBox(height: 14),
                        const Text(
                          '2. FACTORES DE RIESGO RESPIRATORIO Y ANTECEDENTES MÓRBIDOS',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.primary),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilterChip(
                              label: const Text('Tabaquismo'),
                              selected: hasSmoking,
                              onSelected: (v) => setModalState(() => hasSmoking = v),
                            ),
                            FilterChip(
                              label: const Text('EPOC'),
                              selected: hasCopd,
                              onSelected: (v) => setModalState(() => hasCopd = v),
                            ),
                            FilterChip(
                              label: const Text('Asma Bronquial'),
                              selected: hasAsthma,
                              onSelected: (v) => setModalState(() => hasAsthma = v),
                            ),
                            FilterChip(
                              label: const Text('Hipertensión (HTA)'),
                              selected: hasHypertension,
                              onSelected: (v) => setModalState(() => hasHypertension = v),
                            ),
                            FilterChip(
                              label: const Text('Diabetes Mellitus'),
                              selected: hasDiabetes,
                              onSelected: (v) => setModalState(() => hasDiabetes = v),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: allergyCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Alergias a Medicamentos',
                                  hintText: 'Ej. Penicilina, AINES, Ninguna',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: exposureCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Exposición Ocupacional / Ambiental',
                                  hintText: 'Ej. Polvo mineral, biomasa',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final model = PatientModel(
                      id: existing?.id ?? 'pat_${DateTime.now().millisecondsSinceEpoch}',
                      medicalRecordNumber: mrnCtrl.text.trim(),
                      nationalId: rutCtrl.text.trim(),
                      firstName: firstNameCtrl.text.trim(),
                      lastName: lastNameCtrl.text.trim(),
                      birthDate: selectedBirthDate,
                      gender: selectedGender,
                      phone: phoneCtrl.text.trim(),
                      email: emailCtrl.text.trim(),
                      address: addressCtrl.text.trim(),
                      hasSmokingHistory: hasSmoking,
                      hasCopd: hasCopd,
                      hasAsthma: hasAsthma,
                      hasHypertension: hasHypertension,
                      hasDiabetes: hasDiabetes,
                      allergyNotes: allergyCtrl.text.trim().isEmpty ? null : allergyCtrl.text.trim(),
                      occupationalExposure: exposureCtrl.text.trim().isEmpty ? null : exposureCtrl.text.trim(),
                      createdAt: existing?.createdAt ?? DateTime.now(),
                      status: selectedTracking.contains('Alerta') ? 'in_treatment' : 'active',
                      lastConsultationDate: existing?.lastConsultationDate ?? DateTime.now(),
                      lastClinicalActivity: existing?.lastClinicalActivity ?? 'Ficha creada / actualizada en sistema',
                      trackingStatus: selectedTracking,
                    );

                    Navigator.pop(ctx);
                    if (isEditing) {
                      await _repository.updatePatient(model);
                    } else {
                      await _repository.addPatient(model);
                    }
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isEditing
                              ? 'Paciente ${model.fullName} actualizado en PostgreSQL'
                              : 'Paciente ${model.fullName} registrado en PostgreSQL',
                        ),
                        backgroundColor: AppColors.primary,
                      ),
                    );
                  },
                  icon: Icon(isEditing ? Icons.save_rounded : Icons.check_circle_outline, size: 16),
                  label: Text(isEditing ? 'Guardar Cambios' : 'Crear Paciente'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeletePatient(PatientModel patient) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.critical),
            SizedBox(width: 8),
            Text('Eliminar Paciente'),
          ],
        ),
        content: Text(
          '¿Está seguro de eliminar el registro de ${patient.fullName} (${patient.medicalRecordNumber}) de PostgreSQL?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.critical, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, Eliminar'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _repository.deletePatient(patient.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Paciente ${patient.fullName} eliminado de PostgreSQL'),
          backgroundColor: AppColors.critical,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final allPatients = _repository.cachedPatients;
    final alertCount = allPatients.where((p) => p.trackingStatus.toLowerCase().contains('alerta')).length;
    final chronicCount = allPatients.where((p) => p.hasCopd || p.hasAsthma).length;

    return AppScaffold(
      currentRoute: '/patients',
      title: 'Gestión y CRUD de Pacientes',
      subtitle: 'Creación, edición, baja y expediente 360° sincronizado con PostgreSQL y Asistente de Voz',
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            final voice = context.read<DoctorVoiceService>();
            voice.openPanel();
            voice.speakText(
              'Doctora, dígame los datos del paciente que desea agregar o de qué paciente desea escuchar toda su información.',
            );
          },
          icon: const Icon(Icons.mic_rounded, size: 16, color: AppColors.primary),
          label: const Text('Agregar / Consultar por Voz'),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          onPressed: () => _showPatientCrudDialog(),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
          label: const Text('Crear Paciente'),
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bodyW = constraints.maxWidth;
          final isWide = bodyW >= 900;
          final isMobile = bodyW < 560;

          final kpiCards = [
            _buildKpiCard(
              title: 'Total Pacientes Activos',
              value: '${allPatients.length}',
              subtitle: 'Sincronizados en PostgreSQL',
              icon: Icons.people_alt_rounded,
              color: AppColors.primary,
            ),
            _buildKpiCard(
              title: 'En Alerta Respiratoria',
              value: '$alertCount',
              subtitle: 'Hipoxemia / Sospecha TEP',
              icon: Icons.warning_amber_rounded,
              color: AppColors.critical,
            ),
            _buildKpiCard(
              title: 'Con EPOC / Asma',
              value: '$chronicCount',
              subtitle: 'Seguimiento longitudinal',
              icon: Icons.air_rounded,
              color: const Color(0xFF0D9488),
            ),
            _buildKpiCard(
              title: 'Control por Voz IA',
              value: 'Activo',
              subtitle: 'Diga: "Agrega un paciente..."',
              icon: Icons.record_voice_over_rounded,
              color: const Color(0xFF6366F1),
            ),
          ];

          return ListView(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 32, vertical: isMobile ? 16 : 24),
            children: [
              // Top Summary KPI Row (Responsive)
              if (isWide)
                Row(
                  children: [
                    Expanded(child: kpiCards[0]),
                    const SizedBox(width: 14),
                    Expanded(child: kpiCards[1]),
                    const SizedBox(width: 14),
                    Expanded(child: kpiCards[2]),
                    const SizedBox(width: 14),
                    Expanded(child: kpiCards[3]),
                  ],
                )
              else if (bodyW >= 520)
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: kpiCards[0]),
                        const SizedBox(width: 12),
                        Expanded(child: kpiCards[1]),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: kpiCards[2]),
                        const SizedBox(width: 12),
                        Expanded(child: kpiCards[3]),
                      ],
                    ),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    kpiCards[0],
                    const SizedBox(height: 10),
                    kpiCards[1],
                    const SizedBox(height: 10),
                    kpiCards[2],
                    const SizedBox(height: 10),
                    kpiCards[3],
                  ],
                ),

              const SizedBox(height: 20),

              // Search + Filter Chips Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isMobile)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _searchController,
                              onChanged: (_) => _applyLocalFilters(),
                              decoration: InputDecoration(
                                hintText: 'Buscar paciente por nombre, RUT o Ficha...',
                                prefixIcon: const Icon(Icons.search, size: 20),
                                isDense: true,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear, size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          _applyLocalFilters();
                                        },
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: () => context.go('/patients/register'),
                              icon: const Icon(Icons.assignment_ind_outlined, size: 16),
                              label: const Text('Formulario Completo'),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                onChanged: (_) => _applyLocalFilters(),
                                decoration: InputDecoration(
                                  hintText: 'Buscar paciente por nombre, apellido, RUT/DNI o N° de Ficha...',
                                  prefixIcon: const Icon(Icons.search, size: 20),
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                  suffixIcon: _searchController.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.clear, size: 18),
                                          onPressed: () {
                                            _searchController.clear();
                                            _applyLocalFilters();
                                          },
                                        )
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: () => context.go('/patients/register'),
                              icon: const Icon(Icons.assignment_ind_outlined, size: 16),
                              label: const Text('Formulario Completo'),
                            ),
                          ],
                        ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: Text('Todos (${allPatients.length})'),
                            selected: _selectedFilter == 'all',
                            onSelected: (_) {
                              _selectedFilter = 'all';
                              _applyLocalFilters();
                            },
                          ),
                          ChoiceChip(
                            label: Text('Con Alerta ($alertCount)'),
                            selected: _selectedFilter == 'alert',
                            onSelected: (_) {
                              _selectedFilter = 'alert';
                              _applyLocalFilters();
                            },
                          ),
                          ChoiceChip(
                            label: Text('EPOC / Asma ($chronicCount)'),
                            selected: _selectedFilter == 'copd_asthma',
                            onSelected: (_) {
                              _selectedFilter = 'copd_asthma';
                              _applyLocalFilters();
                            },
                          ),
                          ChoiceChip(
                            label: const Text('Atendidos Hoy'),
                            selected: _selectedFilter == 'today',
                            onSelected: (_) {
                              _selectedFilter = 'today';
                              _applyLocalFilters();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // CRUD Patients List
              if (_patients.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: Column(
                        children: [
                          const Icon(Icons.person_search_rounded, size: 48, color: AppColors.textSecondaryLight),
                          const SizedBox(height: 12),
                          const Text(
                            'No se encontraron pacientes con este criterio',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _showPatientCrudDialog(),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Crear Nuevo Paciente'),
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
                    itemCount: _patients.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, index) {
                      final p = _patients[index];
                      final initial = p.firstName.trim().isNotEmpty ? p.firstName.trim()[0].toUpperCase() : 'P';
                      final lastConsultation = p.lastConsultationDate != null
                          ? DateFormat('dd/MM/yyyy • HH:mm').format(p.lastConsultationDate!)
                          : 'Sin atención previa';

                      final riskTags = <String>[
                        if (p.hasCopd) 'EPOC',
                        if (p.hasAsthma) 'Asma',
                        if (p.hasSmokingHistory) 'Tabaquismo',
                        if (p.hasHypertension) 'HTA',
                        if (p.hasDiabetes) 'Diabetes',
                      ];

                      final actionsWrap = Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Escuchar resumen del paciente por voz',
                            icon: const Icon(Icons.volume_up_rounded, color: AppColors.primary, size: 20),
                            onPressed: () {
                              final voice = context.read<DoctorVoiceService>();
                              voice.setActivePatient(p);
                              voice.openPanel();
                              voice.processDoctorCommand('Dime toda la información de ${p.fullName}');
                            },
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              context.read<DoctorVoiceService>().setActivePatient(p);
                              context.go('/patients/${p.id}');
                            },
                            icon: const Icon(Icons.folder_shared_outlined, size: 15),
                            label: const Text('Ficha 360°'),
                          ),
                          ElevatedButton.icon(
                            onPressed: () {
                              context.read<DoctorVoiceService>().setActivePatient(p);
                              context.go('/consultation/new');
                            },
                            icon: const Icon(Icons.medical_services_outlined, size: 15),
                            label: const Text('Consultar'),
                          ),
                          IconButton(
                            tooltip: 'Editar Paciente',
                            icon: const Icon(Icons.edit_outlined, color: AppColors.heading, size: 20),
                            onPressed: () => _showPatientCrudDialog(existing: p),
                          ),
                          IconButton(
                            tooltip: 'Eliminar Paciente',
                            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.critical, size: 20),
                            onPressed: () => _confirmDeletePatient(p),
                          ),
                        ],
                      );

                      final patientDetailsColumn = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                p.fullName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                  color: AppColors.heading,
                                ),
                              ),
                              ClinicalBadge(
                                label: p.medicalRecordNumber,
                                type: ClinicalBadgeType.neutral,
                              ),
                              _buildTrackingBadge(p.trackingStatus),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Edad: ${p.age} años • RUT: ${p.nationalId} • Sexo: ${p.gender} • Tel: ${p.phone}',
                            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Última atención: $lastConsultation',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.heading,
                                ),
                              ),
                              if (riskTags.isNotEmpty)
                                Text(
                                  '• Antecedentes: ${riskTags.join(", ")}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              if (p.allergyNotes != null && p.allergyNotes!.isNotEmpty)
                                Text(
                                  '• Alergia: ${p.allergyNotes}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.critical,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      );

                      return Padding(
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 20, vertical: 14),
                        child: isWide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AppColors.primarySubtle,
                                    child: Text(
                                      initial,
                                      style: const TextStyle(
                                        color: AppColors.primaryDark,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(child: patientDetailsColumn),
                                  const SizedBox(width: 12),
                                  actionsWrap,
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor: AppColors.primarySubtle,
                                        child: Text(
                                          initial,
                                          style: const TextStyle(
                                            color: AppColors.primaryDark,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(child: patientDetailsColumn),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  actionsWrap,
                                ],
                              ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color),
                  ),
                  Text(
                    title,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.heading),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondaryLight),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackingBadge(String status) {
    ClinicalBadgeType type;
    if (status.toLowerCase().contains('alerta')) {
      type = ClinicalBadgeType.urgent;
    } else if (status.toLowerCase().contains('activo')) {
      type = ClinicalBadgeType.warning;
    } else {
      type = ClinicalBadgeType.success;
    }
    return ClinicalBadge(label: status.toUpperCase(), type: type);
  }
}
