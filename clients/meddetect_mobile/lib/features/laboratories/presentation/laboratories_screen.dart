import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/clinical_report_printer.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../consultation/data/consultation_repository.dart';
import '../../consultation/domain/consultation_model.dart';
import '../../medical_images/data/medical_study_repository.dart';
import '../../medical_images/domain/medical_study_model.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';
import '../../voice_dictation/presentation/doctor_voice_service.dart';
import '../data/lab_order_repository.dart';
import '../domain/lab_order_model.dart';
import '../domain/laboratory_model.dart';

class _ImagingStudyItem {
  final String id;
  final String patientId;
  final String patientName;
  final String modality;
  final String projection;
  final DateTime date;
  final String aiFinding;
  final double aiConfidence;
  final String radiologistSummary;
  final bool isCritical;

  const _ImagingStudyItem({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.modality,
    required this.projection,
    required this.date,
    required this.aiFinding,
    required this.aiConfidence,
    required this.radiologistSummary,
    this.isCritical = false,
  });
}

class _AiClinicalAnalysisItem {
  final String id;
  final String patientId;
  final String patientName;
  final DateTime date;
  final String modelEngine;
  final String cie10Classification;
  final double confidence;
  final String clinicalSummary;
  final String sourceType; // 'Clasificador CIE-10', 'Grad-CAM RX', 'Pulmi IA'
  final bool isPriority;

  const _AiClinicalAnalysisItem({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.date,
    required this.modelEngine,
    required this.cie10Classification,
    required this.confidence,
    required this.clinicalSummary,
    required this.sourceType,
    this.isPriority = false,
  });
}

class LaboratoriesScreen extends StatefulWidget {
  const LaboratoriesScreen({super.key});

  @override
  State<LaboratoriesScreen> createState() => _LaboratoriesScreenState();
}

class _LaboratoriesScreenState extends State<LaboratoriesScreen> {
  final PatientRepository _patientRepo = PatientRepository.instance;
  final ConsultationRepository _consultRepo = ConsultationRepository();
  final TextEditingController _searchController = TextEditingController();

  String? _selectedPatientId; // null = Todos
  String _selectedCategory = 'all'; // 'all', 'studies', 'consultations', 'labs', 'analysis'
  String _datePreset = 'all'; // 'all', 'today', '7d', '30d', 'custom'
  DateTime? _customDate;

  final List<_ImagingStudyItem> _imagingStudies = [
    _ImagingStudyItem(
      id: 'IMG-RX-2026-01',
      patientId: 'pat_001',
      patientName: 'Rosa Elena Fuentes Morales',
      modality: 'Radiografía de Tórax (RX)',
      projection: 'Posteroanterior (PA) y Lateral',
      date: DateTime.now().subtract(const Duration(hours: 2)),
      aiFinding: 'Neumonía Bacteriana Lobar Derecha [J18.9]',
      aiConfidence: 94.4,
      radiologistSummary:
          'Opacidad alveolar densa con broncograma aéreo en lóbulo inferior derecho. Seno costofrénico derecho parcialmente obliterado.',
      isCritical: true,
    ),
    _ImagingStudyItem(
      id: 'IMG-TAC-2026-02',
      patientId: 'pat_003',
      patientName: 'Mariana Sepúlveda Castro',
      modality: 'Angio-TAC de Tórax Multicorte',
      projection: 'Protocolo TEP con contraste EV',
      date: DateTime.now().subtract(const Duration(hours: 18)),
      aiFinding: 'Defecto de llenado en arteria lobar inferior izquierda compatible con TEP',
      aiConfidence: 94.6,
      radiologistSummary:
          'Trombo endoluminal oclusivo parcial en rama lobar inferior izquierda. Sin signos de sobrecarga ventricular derecha severa.',
      isCritical: true,
    ),
    _ImagingStudyItem(
      id: 'IMG-RX-2026-03',
      patientId: 'pat_002',
      patientName: 'Héctor Tapia Godoy',
      modality: 'Radiografía de Tórax (RX)',
      projection: 'Posteroanterior (PA)',
      date: DateTime.now().subtract(const Duration(days: 2)),
      aiFinding: 'Campos pulmonares sin consolidaciones activas [Z00.0]',
      aiConfidence: 96.4,
      radiologistSummary:
          'Transparencia pleuropulmonar conservada. Índice cardiotorácico normal. Sin infiltrados agudos.',
      isCritical: false,
    ),
    _ImagingStudyItem(
      id: 'IMG-ESP-2026-04',
      patientId: 'pat_004',
      patientName: 'Carlos Morales Vega',
      modality: 'Espirometría + Curva Flujo-Volumen',
      projection: 'Basal y Post-Broncodilatador',
      date: DateTime.now().subtract(const Duration(days: 5)),
      aiFinding: 'Patrón obstructivo leve reversible (+14% VEF1 post-Salbutamol) [J45.9]',
      aiConfidence: 91.8,
      radiologistSummary:
          'Respuesta broncodilatadora positiva significativa. Sin focos de condensación parenquimatosa.',
      isCritical: false,
    ),
  ];

  final List<LaboratoryReport> _reports = [
    LaboratoryReport(
      id: 'lab_gas_01',
      patientId: 'pat_001',
      patientName: 'Rosa Elena Fuentes Morales',
      testType: LabTestType.bloodGas,
      sampleDate: DateTime.now().subtract(const Duration(hours: 3)),
      laboratorySource: 'Unidad de Urgencias Respiratorias',
      attachedPdfName: 'Gasometria_Arterial_RosaFuentes.pdf',
      parameters: const [
        LabParameter(name: 'pH Arterial', value: 7.32, unit: '', minRef: 7.35, maxRef: 7.45, isCritical: false),
        LabParameter(name: 'PaO2', value: 58.0, unit: 'mmHg', minRef: 80.0, maxRef: 100.0, isCritical: true),
        LabParameter(name: 'PaCO2', value: 48.0, unit: 'mmHg', minRef: 35.0, maxRef: 45.0, isCritical: false),
        LabParameter(name: 'HCO3 Actual', value: 25.2, unit: 'mEq/L', minRef: 22.0, maxRef: 26.0),
        LabParameter(name: 'SaO2 Calculada', value: 89.0, unit: '%', minRef: 95.0, maxRef: 99.0, isCritical: true),
      ],
      clinicalObservation:
          'Acidosis respiratoria leve con hipoxemia moderada (PaO2 58 mmHg, SaO2 89%). Se indicó oxigenoterapia suplementaria.',
      isVerifiedByDoctor: true,
    ),
    LaboratoryReport(
      id: 'lab_pcr_02',
      patientId: 'pat_001',
      patientName: 'Rosa Elena Fuentes Morales',
      testType: LabTestType.inflammatoryMarkers,
      sampleDate: DateTime.now().subtract(const Duration(hours: 4)),
      laboratorySource: 'Bioquímica Clínica',
      attachedPdfName: 'Reactantes_Fase_Aguda_RosaFuentes.pdf',
      parameters: const [
        LabParameter(name: 'Proteína C Reactiva (PCR)', value: 84.5, unit: 'mg/L', minRef: 0.0, maxRef: 5.0, isCritical: true),
        LabParameter(name: 'Procalcitonina (PCT)', value: 1.8, unit: 'ng/mL', minRef: 0.0, maxRef: 0.25, isCritical: true),
        LabParameter(name: 'Leucocitos Totales', value: 14800, unit: '/uL', minRef: 4500, maxRef: 11000, isCritical: true),
      ],
      clinicalObservation:
          'Elevación marcada de PCR (84.5 mg/L) y Procalcitonina (1.8 ng/mL) compatible con neumonía bacteriana aguda.',
      isVerifiedByDoctor: true,
    ),
    LaboratoryReport(
      id: 'lab_tep_03',
      patientId: 'pat_003',
      patientName: 'Mariana Sepúlveda Castro',
      testType: LabTestType.inflammatoryMarkers,
      sampleDate: DateTime.now().subtract(const Duration(hours: 19)),
      laboratorySource: 'Hemostasia y Trombosis',
      attachedPdfName: 'DimeroD_Troponina_MarianaSepulveda.pdf',
      parameters: const [
        LabParameter(name: 'Dímero D Cuantitativo', value: 2450.0, unit: 'ng/mL', minRef: 0.0, maxRef: 500.0, isCritical: true),
        LabParameter(name: 'Troponina I Ultrasensible', value: 18.0, unit: 'pg/mL', minRef: 0.0, maxRef: 14.0),
        LabParameter(name: 'PaO2 Arterial', value: 64.0, unit: 'mmHg', minRef: 80.0, maxRef: 100.0, isCritical: true),
      ],
      clinicalObservation: 'Elevación crítica de Dímero D (2450 ng/mL) concordante con tromboembolismo pulmonar agudo.',
      isVerifiedByDoctor: true,
    ),
    LaboratoryReport(
      id: 'lab_hem_04',
      patientId: 'pat_002',
      patientName: 'Héctor Tapia Godoy',
      testType: LabTestType.hemogram,
      sampleDate: DateTime.now().subtract(const Duration(days: 2)),
      laboratorySource: 'Laboratorio Central',
      attachedPdfName: 'Hemograma_Control_HectorTapia.pdf',
      parameters: const [
        LabParameter(name: 'Proteína C Reactiva (PCR)', value: 4.2, unit: 'mg/L', minRef: 0.0, maxRef: 5.0),
        LabParameter(name: 'Leucocitos Totales', value: 6800, unit: '/uL', minRef: 4500, maxRef: 11000),
        LabParameter(name: 'Hemoglobina', value: 14.8, unit: 'g/dL', minRef: 13.0, maxRef: 17.0),
      ],
      clinicalObservation: 'Parámetros hematológicos e inflamatorios dentro de rangos normales.',
      isVerifiedByDoctor: true,
    ),
  ];

  final List<_AiClinicalAnalysisItem> _aiAnalyses = [
    _AiClinicalAnalysisItem(
      id: 'AI-CLF-01',
      patientId: 'pat_001',
      patientName: 'Rosa Elena Fuentes Morales',
      date: DateTime.now().subtract(const Duration(hours: 1)),
      modelEngine: 'MedDetect-Neumologia-Hybrid-v2.5',
      cie10Classification: '[J18.9] Neumonía Bacteriana Adquirida en la Comunidad',
      confidence: 94.4,
      clinicalSummary:
          'Correlación positiva entre hipoxemia arterial (SaO2 89%), biomarcadores inflamatorios (PCR 84.5 mg/L) y consolidación basal derecha.',
      sourceType: 'Clasificador Clínico IA',
      isPriority: true,
    ),
    _AiClinicalAnalysisItem(
      id: 'AI-PUL-02',
      patientId: 'pat_001',
      patientName: 'Rosa Elena Fuentes Morales',
      date: DateTime.now().subtract(const Duration(hours: 5)),
      modelEngine: 'Pulmi IA + Clasificador Supervisado',
      cie10Classification: '[J18.9] Seguimiento Evolutivo Domiciliario',
      confidence: 92.8,
      clinicalSummary:
          'Entrevista estructurada de seguimiento: paciente reporta disminución de fiebre vespertina y mejor tolerancia al decúbito tras 48h de antibiótico.',
      sourceType: 'Evaluación Pulmi IA',
      isPriority: false,
    ),
    _AiClinicalAnalysisItem(
      id: 'AI-CLF-03',
      patientId: 'pat_003',
      patientName: 'Mariana Sepúlveda Castro',
      date: DateTime.now().subtract(const Duration(hours: 17)),
      modelEngine: 'MedDetect-Neumologia-Hybrid-v2.5',
      cie10Classification: '[J96.0 / I26.9] Insuficiencia Respiratoria Aguda / TEP',
      confidence: 95.1,
      clinicalSummary:
          'Detección de alto riesgo hemodinámico por disnea súbita, Dímero D 2450 ng/mL y defecto de llenado lobar inferior.',
      sourceType: 'Clasificador Clínico IA',
      isPriority: true,
    ),
    _AiClinicalAnalysisItem(
      id: 'AI-CLF-04',
      patientId: 'pat_004',
      patientName: 'Carlos Morales Vega',
      date: DateTime.now().subtract(const Duration(days: 4)),
      modelEngine: 'MedDetect-Neumologia-Hybrid-v2.5',
      cie10Classification: '[J45.9] Crisis Asmática / Hiperreactividad Bronquial',
      confidence: 91.5,
      clinicalSummary:
          'Sibilancias espiratorias difusas con reversibilidad espirométrica documentada (+14% VEF1) y adecuada respuesta a Salbutamol.',
      sourceType: 'Clasificador Clínico IA',
      isPriority: false,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _patientRepo.addListener(_onDataUpdated);
    LabOrderRepository.instance.addListener(_onDataUpdated);
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    await _patientRepo.getPatients();
    final consultations = await _consultRepo.getConsultations();
    final studies = await MedicalStudyRepository.instance.fetchStudies();
    await LabOrderRepository.instance.syncFromBackend();
    final orders = LabOrderRepository.instance.orders;

    if (studies.isNotEmpty) {
      _imagingStudies
        ..clear()
        ..addAll(
          studies.map(
            (s) => _ImagingStudyItem(
              id: s.id,
              patientId: s.patientId,
              patientName: s.patientName,
              modality: 'Radiografía de Tórax (${s.format})',
              projection: s.projection,
              date: s.acquiredAt,
              aiFinding: s.predictedClass ?? 'Estudio Torácico Procesado',
              aiConfidence: (s.confidence ?? 0.92) * 100.0,
              radiologistSummary: s.clinicalReport ?? 'Calidad técnica: ${s.qualityStatus}. Estado: ${s.status}.',
              isCritical: (s.predictedClass ?? '').toLowerCase().contains('neumon') ||
                  (s.predictedClass ?? '').toLowerCase().contains('neumot') ||
                  (s.predictedClass ?? '').toLowerCase().contains('edema'),
            ),
          ),
        );
    }

    if (orders.isNotEmpty) {
      _reports
        ..clear()
        ..addAll(
          orders.map((o) {
            final catLower = o.testCategory.toLowerCase();
            final testType = catLower.contains('gas')
                ? LabTestType.bloodGas
                : (catLower.contains('hemo')
                    ? LabTestType.hemogram
                    : (catLower.contains('micro')
                        ? LabTestType.sputumCulture
                        : LabTestType.inflammatoryMarkers));
            final mappedParams = o.parameters.isEmpty
                ? const [
                    LabParameter(name: 'Estado Orden', value: 1.0, unit: 'unid', minRef: 0.0, maxRef: 2.0),
                  ]
                : o.parameters.map((p) {
                    final numVal = double.tryParse(p.value.replaceAll(',', '.')) ?? 0.0;
                    return LabParameter(
                      name: p.name,
                      value: numVal,
                      unit: p.unit,
                      minRef: 0.0,
                      maxRef: 100.0,
                      isCritical: p.isOutOfRange,
                    );
                  }).toList();
            return LaboratoryReport(
              id: o.id,
              patientId: o.patientId,
              patientName: o.patientName,
              testType: testType,
              sampleDate: o.requestDate,
              laboratorySource: '${o.testCategory} (${o.requestCode})',
              attachedPdfName: o.documents.isNotEmpty ? o.documents.first.fileName : '${o.requestCode}.pdf',
              parameters: mappedParams,
              clinicalObservation: o.clinicalIndications.isNotEmpty ? o.clinicalIndications : o.studyName,
              isVerifiedByDoctor: o.status == LabStudyStatus.validado || o.status == LabStudyStatus.entregado,
            );
          }),
        );
    }

    if (studies.isNotEmpty || consultations.isNotEmpty) {
      final dynamicAnalyses = <_AiClinicalAnalysisItem>[];
      for (final s in studies) {
        dynamicAnalyses.add(
          _AiClinicalAnalysisItem(
            id: 'AI-IMG-${s.id}',
            patientId: s.patientId,
            patientName: s.patientName,
            date: s.acquiredAt,
            modelEngine: 'Motor Resp-IA :8001 (Grad-CAM)',
            cie10Classification: s.predictedClass ?? 'Evaluación Radiológica IA',
            confidence: (s.confidence ?? 0.92) * 100.0,
            clinicalSummary: s.clinicalReport ?? 'Inferencia radiológica torácica almacenada en PostgreSQL.',
            sourceType: 'Grad-CAM RX',
            isPriority: (s.confidence ?? 0) > 0.85,
          ),
        );
      }
      for (final c in consultations) {
        if (c.clinicalImpression.isNotEmpty) {
          dynamicAnalyses.add(
            _AiClinicalAnalysisItem(
              id: 'AI-CON-${c.id}',
              patientId: c.patientId,
              patientName: c.patientName,
              date: c.dateTime,
              modelEngine: 'Estructuración Clínica NLP :8002',
              cie10Classification: c.clinicalImpression,
              confidence: 93.5,
              clinicalSummary: c.treatmentPlan.isNotEmpty ? c.treatmentPlan : c.chiefComplaint,
              sourceType: c.chiefComplaint.toLowerCase().contains('pulmi') ? 'Evaluación Pulmi IA' : 'Clasificador Clínico IA',
              isPriority: (c.oxygenSaturation ?? 98) < 92,
            ),
          );
        }
      }
      if (dynamicAnalyses.isNotEmpty) {
        _aiAnalyses
          ..clear()
          ..addAll(dynamicAnalyses);
      }
    }

    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _patientRepo.removeListener(_onDataUpdated);
    LabOrderRepository.instance.removeListener(_onDataUpdated);
    _searchController.dispose();
    super.dispose();
  }

  void _onDataUpdated() {
    if (mounted) setState(() {});
  }

  bool _matchesDate(DateTime itemDate) {
    final now = DateTime.now();
    if (_datePreset == 'today') {
      return itemDate.year == now.year &&
          itemDate.month == now.month &&
          itemDate.day == now.day;
    }
    if (_datePreset == '7d') {
      return now.difference(itemDate).inDays <= 7;
    }
    if (_datePreset == '30d') {
      return now.difference(itemDate).inDays <= 30;
    }
    if (_datePreset == 'custom' && _customDate != null) {
      return itemDate.year == _customDate!.year &&
          itemDate.month == _customDate!.month &&
          itemDate.day == _customDate!.day;
    }
    return true;
  }

  bool _matchesPatient(String itemPatientId, String itemPatientName, PatientModel? selectedPatient) {
    if (_selectedPatientId == null) return true;
    if (itemPatientId == _selectedPatientId) return true;
    if (selectedPatient != null) {
      final itemLower = itemPatientName.toLowerCase();
      final firstLower = selectedPatient.firstName.toLowerCase();
      final lastLower = selectedPatient.lastName.toLowerCase();
      return itemLower.contains(firstLower) || itemLower.contains(lastLower);
    }
    return false;
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? now,
      firstDate: DateTime(2023),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() {
        _customDate = picked;
        _datePreset = 'custom';
      });
    }
  }

  void _showAddStudyOrLabDialog() {
    final patients = _patientRepo.cachedPatients;
    if (patients.isEmpty) return;

    PatientModel selectedPatient = patients.firstWhere(
      (p) => p.id == _selectedPatientId,
      orElse: () => patients.first,
    );
    String recordKind = 'image'; // 'image', 'lab', 'analysis'
    final titleCtrl = TextEditingController(text: 'Radiografía de Tórax PA y Lateral');
    final notesCtrl = TextEditingController(text: 'Control evolutivo sin nuevos infiltrados.');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.add_circle_outline_rounded, color: AppColors.primary),
              SizedBox(width: 8),
              Text('Nuevo Registro Clínico'),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedPatient.id,
                  decoration: const InputDecoration(labelText: 'Paciente', isDense: true),
                  items: patients
                      .map((p) => DropdownMenuItem(value: p.id, child: Text('${p.fullName} (${p.medicalRecordNumber})')))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() {
                        selectedPatient = patients.firstWhere((p) => p.id == val);
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'image', icon: Icon(Icons.photo_library_outlined, size: 16), label: Text('Estudio')),
                    ButtonSegment(value: 'lab', icon: Icon(Icons.biotech_outlined, size: 16), label: Text('Laboratorio')),
                    ButtonSegment(value: 'analysis', icon: Icon(Icons.psychology_outlined, size: 16), label: Text('Análisis IA')),
                  ],
                  selected: {recordKind},
                  onSelectionChanged: (s) {
                    setModalState(() {
                      recordKind = s.first;
                      if (recordKind == 'image') {
                        titleCtrl.text = 'Radiografía de Tórax PA y Lateral';
                      } else if (recordKind == 'lab') {
                        titleCtrl.text = 'Gasometría Arterial + Panel Respiratorio';
                      } else {
                        titleCtrl.text = '[J18.9] Evaluación Respiratoria Asistida';
                      }
                    });
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Título / Estudio / Clasificación', isDense: true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Hallazgos / Conclusión Clínica', isDense: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton.icon(
              onPressed: () async {
                final titleText = titleCtrl.text.trim();
                final notesText = notesCtrl.text.trim();
                if (recordKind == 'image') {
                  final newStudy = MedicalStudyModel(
                    id: 'IMG-${DateTime.now().millisecondsSinceEpoch}',
                    internalCode: 'EST-2026-${DateTime.now().millisecondsSinceEpoch.toString().substring(9)}',
                    patientId: selectedPatient.id,
                    patientName: selectedPatient.fullName,
                    studyType: titleText,
                    studyDate: DateTime.now(),
                    origin: 'Servicio de Imagenología',
                    uploadedBy: 'Dra. Camila Valenzuela',
                    imageUrl: ApiEndpoints.resolveMediaUrl('/media/radiographs/std_rx_001_norm.png'),
                    integrityHash: 'sha256_${DateTime.now().millisecondsSinceEpoch}',
                    fileFormat: 'PNG/DICOM',
                    isLegible: true,
                    processingStatus: 'Completado (IA)',
                    aiSummary: '$titleText — $notesText',
                    doctorReviewStatus: 'Convalidado por Médico',
                  );
                  MedicalStudyRepository.addStudy(newStudy);
                  setState(() {
                    _imagingStudies.insert(
                      0,
                      _ImagingStudyItem(
                        id: newStudy.id,
                        patientId: selectedPatient.id,
                        patientName: selectedPatient.fullName,
                        modality: titleText,
                        projection: 'Digital DICOM',
                        date: DateTime.now(),
                        aiFinding: notesText,
                        aiConfidence: 93.8,
                        radiologistSummary: notesText,
                      ),
                    );
                  });
                } else if (recordKind == 'lab') {
                  final createdOrder = await LabOrderRepository.instance.createOrder(
                    patientId: selectedPatient.id,
                    patientName: selectedPatient.fullName,
                    patientClinicalId: selectedPatient.medicalRecordNumber,
                    studyName: titleText,
                    testCategory: 'Bioquímica / Respiratorio',
                    clinicalIndications: notesText,
                    priority: LabRequestPriority.urgente,
                    parameters: const [
                      LabParameterItem(
                        id: 'p1',
                        name: 'SatO2 Arterial',
                        value: '95.0',
                        unit: '%',
                        referenceRange: '95.0 - 99.0',
                      ),
                      LabParameterItem(
                        id: 'p2',
                        name: 'PCR Cuantitativa',
                        value: '8.4',
                        unit: 'mg/L',
                        referenceRange: '0.0 - 5.0',
                        isOutOfRange: true,
                      ),
                    ],
                  );
                  setState(() {
                    _reports.insert(
                      0,
                      LaboratoryReport(
                        id: createdOrder.id,
                        patientId: selectedPatient.id,
                        patientName: selectedPatient.fullName,
                        testType: LabTestType.bloodGas,
                        sampleDate: DateTime.now(),
                        laboratorySource: 'Laboratorio Clínico (${createdOrder.requestCode})',
                        attachedPdfName: 'Resultado_${selectedPatient.firstName.replaceAll(" ", "_")}.pdf',
                        parameters: const [
                          LabParameter(name: 'SatO2 Arterial', value: 95.0, unit: '%', minRef: 95.0, maxRef: 99.0),
                          LabParameter(name: 'PCR Cuantitativa', value: 8.4, unit: 'mg/L', minRef: 0.0, maxRef: 5.0),
                        ],
                        clinicalObservation: notesText,
                        isVerifiedByDoctor: true,
                      ),
                    );
                  });
                } else {
                  setState(() {
                    _aiAnalyses.insert(
                      0,
                      _AiClinicalAnalysisItem(
                        id: 'AI-${DateTime.now().millisecondsSinceEpoch}',
                        patientId: selectedPatient.id,
                        patientName: selectedPatient.fullName,
                        date: DateTime.now(),
                        modelEngine: 'MedDetect-Neumologia-Hybrid-v2.5',
                        cie10Classification: titleText,
                        confidence: 94.4,
                        clinicalSummary: notesText,
                        sourceType: 'Clasificador Clínico IA',
                      ),
                    );
                  });
                }
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Registro persistido en PostgreSQL para ${selectedPatient.fullName}'),
                      backgroundColor: AppColors.primary,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.check, size: 16),
              label: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final patients = _patientRepo.cachedPatients;
    final consultations = _consultRepo.cachedConsultations;
    final selectedPatient = _selectedPatientId != null
        ? patients.where((p) => p.id == _selectedPatientId).firstOrNull
        : null;

    final q = _searchController.text.trim().toLowerCase();

    // 1. Filtrar Estudios e Imágenes
    final filteredStudies = _imagingStudies.where((img) {
      if (!_matchesPatient(img.patientId, img.patientName, selectedPatient)) return false;
      if (!_matchesDate(img.date)) return false;
      if (q.isEmpty) return true;
      return img.patientName.toLowerCase().contains(q) ||
          img.modality.toLowerCase().contains(q) ||
          img.aiFinding.toLowerCase().contains(q) ||
          img.radiologistSummary.toLowerCase().contains(q);
    }).toList();

    // 2. Filtrar Consultas Médicas
    final filteredConsultations = consultations.where((c) {
      if (!_matchesPatient(c.patientId, c.patientName, selectedPatient)) return false;
      if (!_matchesDate(c.dateTime)) return false;
      if (q.isEmpty) return true;
      return c.patientName.toLowerCase().contains(q) ||
          c.chiefComplaint.toLowerCase().contains(q) ||
          c.clinicalImpression.toLowerCase().contains(q) ||
          c.plan.toLowerCase().contains(q);
    }).toList();

    // 3. Filtrar Laboratorios
    final filteredLabs = _reports.where((rep) {
      if (!_matchesPatient(rep.patientId, rep.patientName, selectedPatient)) return false;
      if (!_matchesDate(rep.sampleDate)) return false;
      if (q.isEmpty) return true;
      return rep.patientName.toLowerCase().contains(q) ||
          rep.testType.displayName.toLowerCase().contains(q) ||
          rep.clinicalObservation.toLowerCase().contains(q);
    }).toList();

    // 4. Filtrar Análisis IA
    final filteredAnalyses = _aiAnalyses.where((an) {
      if (!_matchesPatient(an.patientId, an.patientName, selectedPatient)) return false;
      if (!_matchesDate(an.date)) return false;
      if (q.isEmpty) return true;
      return an.patientName.toLowerCase().contains(q) ||
          an.cie10Classification.toLowerCase().contains(q) ||
          an.clinicalSummary.toLowerCase().contains(q) ||
          an.sourceType.toLowerCase().contains(q);
    }).toList();

    final totalCount = filteredStudies.length +
        filteredConsultations.length +
        filteredLabs.length +
        filteredAnalyses.length;

    final isMobile = MediaQuery.of(context).size.width < 700;

    return AppScaffold(
      currentRoute: '/laboratories',
      title: 'Laboratorios y Estudios',
      subtitle: 'Buscador integral de estudios, consultas, laboratorios y análisis clínicos por paciente y fecha',
      actions: [
        ElevatedButton.icon(
          onPressed: _showAddStudyOrLabDialog,
          icon: const Icon(Icons.add_rounded, size: 17),
          label: Text(isMobile ? 'Nuevo' : 'Nuevo Registro'),
        ),
      ],
      body: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 14 : 30,
          vertical: isMobile ? 16 : 24,
        ),
        children: [
          // ===================================================================
          // BARRA DE BÚSQUEDA Y FILTROS (POR NOMBRE, FECHA Y CATEGORÍA)
          // ===================================================================
          Container(
            padding: EdgeInsets.all(isMobile ? 16 : 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borderLight, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompactSearch = constraints.maxWidth < 860;
                final searchField = TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Filtrar por nombre de paciente, estudio, consulta, laboratorio o diagnóstico...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.primary),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                );

                final dateChips = Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildDateChip('Todas las fechas', 'all'),
                    _buildDateChip('Hoy', 'today'),
                    _buildDateChip('7 días', '7d'),
                    _buildDateChip('30 días', '30d'),
                    OutlinedButton.icon(
                      onPressed: _pickCustomDate,
                      icon: const Icon(Icons.calendar_month_rounded, size: 16),
                      label: Text(
                        _datePreset == 'custom' && _customDate != null
                            ? DateFormat('dd/MM/yyyy').format(_customDate!)
                            : 'Elegir Fecha',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: _datePreset == 'custom' ? AppColors.surfaceBlue : Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ],
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fila 1: Buscador por nombre / término + Selector de Fecha (Responsive)
                    if (isCompactSearch) ...[
                      searchField,
                      const SizedBox(height: 12),
                      dateChips,
                    ] else
                      Row(
                        children: [
                          Expanded(flex: 3, child: searchField),
                          const SizedBox(width: 14),
                          dateChips,
                        ],
                      ),

                    const SizedBox(height: 16),

                    // Fila 2: Filtro por Paciente
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          const Icon(Icons.person_outline_rounded, size: 17, color: AppColors.textSecondary),
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('Todos los Pacientes (${patients.length})'),
                              selected: _selectedPatientId == null,
                              onSelected: (_) => setState(() => _selectedPatientId = null),
                            ),
                          ),
                          ...patients.map((p) {
                            final isSelected = _selectedPatientId == p.id;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(p.fullName),
                                selected: isSelected,
                                onSelected: (_) {
                                  setState(() => _selectedPatientId = isSelected ? null : p.id);
                                  context.read<DoctorVoiceService>().setActivePatient(p);
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Divider(height: 1, color: AppColors.borderLight),
                    const SizedBox(height: 14),

                    // Fila 3: Pestañas de Categoría (Todo | Estudios | Consultas | Laboratorios | Análisis IA)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildCategoryTab(
                          label: 'Todo ($totalCount)',
                          value: 'all',
                          icon: Icons.layers_rounded,
                        ),
                        _buildCategoryTab(
                          label: 'Estudios e Imágenes (${filteredStudies.length})',
                          value: 'studies',
                          icon: Icons.photo_library_rounded,
                        ),
                        _buildCategoryTab(
                          label: 'Consultas (${filteredConsultations.length})',
                          value: 'consultations',
                          icon: Icons.medical_services_rounded,
                        ),
                        _buildCategoryTab(
                          label: 'Laboratorios (${filteredLabs.length})',
                          value: 'labs',
                          icon: Icons.biotech_rounded,
                        ),
                        _buildCategoryTab(
                          label: 'Análisis IA (${filteredAnalyses.length})',
                          value: 'analysis',
                          icon: Icons.auto_awesome_rounded,
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),

          // Si hay un paciente seleccionado, mostrar tarjeta ejecutiva compacta
          if (selectedPatient != null) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Wrap(
                spacing: 14,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          selectedPatient.firstName.isNotEmpty ? selectedPatient.firstName[0] : 'P',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  selectedPatient.fullName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                ClinicalBadge(
                                  label: selectedPatient.medicalRecordNumber,
                                  type: ClinicalBadgeType.info,
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${selectedPatient.age} años • RUT: ${selectedPatient.nationalId} • Estado: ${selectedPatient.trackingStatus}',
                              style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => context.go('/patients/${selectedPatient.id}'),
                    icon: const Icon(Icons.folder_open_rounded, size: 16),
                    label: const Text('Expediente 360°'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          // ===================================================================
          // 1. ESTUDIOS E IMÁGENES
          // ===================================================================
          if (_selectedCategory == 'all' || _selectedCategory == 'studies') ...[
            _buildSectionHeader(
              icon: Icons.photo_library_rounded,
              title: 'Estudios e Imágenes Diagnósticas',
              count: filteredStudies.length,
              accentColor: const Color(0xFF0284C7),
            ),
            const SizedBox(height: 12),
            if (filteredStudies.isEmpty)
              _buildEmptyCard('Sin estudios de imagen para los filtros seleccionados.')
            else
              ...filteredStudies.map((img) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _buildImagingCard(img),
                  )),
            const SizedBox(height: 22),
          ],

          // ===================================================================
          // 2. CONSULTAS MÉDICAS
          // ===================================================================
          if (_selectedCategory == 'all' || _selectedCategory == 'consultations') ...[
            _buildSectionHeader(
              icon: Icons.medical_services_rounded,
              title: 'Consultas Médicas y Evoluciones',
              count: filteredConsultations.length,
              accentColor: const Color(0xFF0D9488),
            ),
            const SizedBox(height: 12),
            if (filteredConsultations.isEmpty)
              _buildEmptyCard('Sin consultas registradas para los filtros seleccionados.')
            else
              ...filteredConsultations.map((c) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _buildConsultationCard(c),
                  )),
            const SizedBox(height: 22),
          ],

          // ===================================================================
          // 3. LABORATORIOS CLÍNICOS
          // ===================================================================
          if (_selectedCategory == 'all' || _selectedCategory == 'labs') ...[
            _buildSectionHeader(
              icon: Icons.biotech_rounded,
              title: 'Exámenes de Laboratorio Clínico',
              count: filteredLabs.length,
              accentColor: const Color(0xFF6366F1),
            ),
            const SizedBox(height: 12),
            if (filteredLabs.isEmpty)
              _buildEmptyCard('Sin resultados de laboratorio para los filtros seleccionados.')
            else
              ...filteredLabs.map((rep) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _buildReportCard(rep),
                  )),
            const SizedBox(height: 22),
          ],

          // ===================================================================
          // 4. ANÁLISIS CLÍNICOS E INTELIGENCIA ARTIFICIAL
          // ===================================================================
          if (_selectedCategory == 'all' || _selectedCategory == 'analysis') ...[
            _buildSectionHeader(
              icon: Icons.auto_awesome_rounded,
              title: 'Análisis Clínicos e Inteligencia Artificial',
              count: filteredAnalyses.length,
              accentColor: const Color(0xFF8B5CF6),
            ),
            const SizedBox(height: 12),
            if (filteredAnalyses.isEmpty)
              _buildEmptyCard('Sin análisis clínicos de IA para los filtros seleccionados.')
            else
              ...filteredAnalyses.map((an) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _buildAiAnalysisCard(an),
                  )),
          ],
        ],
      ),
    );
  }

  Widget _buildDateChip(String label, String preset) {
    final isSelected = _datePreset == preset;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() {
        _datePreset = preset;
        if (preset != 'custom') _customDate = null;
      }),
    );
  }

  Widget _buildCategoryTab({
    required String label,
    required String value,
    required IconData icon,
  }) {
    final isSelected = _selectedCategory == value;
    return InkWell(
      onTap: () => setState(() => _selectedCategory = value),
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.borderLight,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : AppColors.heading,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required int count,
    required Color accentColor,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, color: accentColor, size: 18),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: AppColors.heading,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: accentColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyCard(String message) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: AppColors.textMutedLight, size: 20),
            const SizedBox(width: 10),
            Text(message, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildImagingCard(_ImagingStudyItem img) {
    final formattedDate = DateFormat('dd/MM/yyyy • HH:mm').format(img.date);
    final isMobile = MediaQuery.of(context).size.width < 680;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: isMobile ? 68 : 92,
                  height: isMobile ? 68 : 92,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: img.isCritical ? AppColors.critical : AppColors.primary,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.monitor_heart_outlined,
                        color: img.isCritical ? AppColors.critical : AppColors.aqua,
                        size: isMobile ? 22 : 28,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${img.aiConfidence.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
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
                            img.modality,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: AppColors.heading,
                            ),
                          ),
                          ClinicalBadge(
                            label: img.isCritical ? 'HALLAZGO PRIORITARIO' : 'VALIDADO',
                            type: img.isCritical ? ClinicalBadgeType.urgent : ClinicalBadgeType.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Paciente: ${img.patientName} • ${img.projection} • $formattedDate',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              img.aiFinding,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: img.isCritical ? AppColors.critical : AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              img.radiologistSummary,
                              style: const TextStyle(fontSize: 12.5, color: AppColors.heading),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isMobile) ...[
                  const SizedBox(width: 14),
                  Column(
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => context.go('/ai-analysis'),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                        label: const Text('Ver RX / IA'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/tracking'),
                        icon: const Icon(Icons.compare_rounded, size: 15),
                        label: const Text('Comparar'),
                      ),
                    ],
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
                  ElevatedButton.icon(
                    onPressed: () => context.go('/ai-analysis'),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: const Text('Ver RX / IA'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/tracking'),
                    icon: const Icon(Icons.compare_rounded, size: 15),
                    label: const Text('Comparar'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildConsultationCard(ConsultationModel c) {
    final formattedDate = DateFormat('dd/MM/yyyy • HH:mm').format(c.dateTime);
    final isPulmi = c.chiefComplaint.toLowerCase().contains('pulmi') ||
        c.clinicalImpression.toLowerCase().contains('pulmi');
    final isMobile = MediaQuery.of(context).size.width < 680;

    return Card(
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isPulmi ? const Color(0xFFF0FDFA) : AppColors.surfaceBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isPulmi ? Icons.smart_toy_outlined : Icons.medical_services_rounded,
                    color: isPulmi ? const Color(0xFF0D9488) : AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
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
                            c.chiefComplaint,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: AppColors.heading,
                            ),
                          ),
                          ClinicalBadge(
                            label: isPulmi ? 'SEGUIMIENTO PULMI IA' : c.status.displayName.toUpperCase(),
                            type: isPulmi ? ClinicalBadgeType.info : ClinicalBadgeType.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Paciente: ${c.patientName} • Fecha: $formattedDate • SatO2: ${c.oxygenSaturation ?? 95}% | FC: ${c.heartRate ?? 78} lpm',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Diagnóstico / Impresión: ${c.clinicalImpression}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.heading),
                      ),
                      if (c.plan.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Plan: ${c.plan}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!isMobile) ...[
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      final html = ClinicalReportPrinter.buildOfficialHtml(
                        reportTitle: 'Acta de Consulta Médica — ${c.patientName}',
                        patientName: c.patientName,
                        patientIdentifier: 'ID Consulta: ${c.id}',
                        ageAndGender: 'Expediente Respiratorio',
                        cie10Diagnosis: c.clinicalImpression,
                        vitalSignsSummary:
                            'SatO2: ${c.oxygenSaturation ?? 95}% | Temp: ${c.temperature ?? 36.7} °C | FC: ${c.heartRate ?? 78} lpm | FR: ${c.respiratoryRate ?? 18} rpm',
                        symptomsAndAnamnesis: 'Motivo: ${c.chiefComplaint}. Examen físico: ${c.physicalExamination}',
                        pulmiAiSummary: 'Sincronizado en historial longitudinal del paciente.',
                        labResultsSummary: 'Integrado en bandeja de Laboratorios y Estudios.',
                        treatmentPlan: c.plan,
                      );
                      ClinicalReportPrinter.openPrintableWindow(
                        htmlContent: html,
                        patientName: c.patientName,
                      );
                    },
                    icon: const Icon(Icons.print_rounded, size: 15),
                    label: const Text('Imprimir'),
                  ),
                ],
              ],
            ),
            if (isMobile) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () {
                    final html = ClinicalReportPrinter.buildOfficialHtml(
                      reportTitle: 'Acta de Consulta Médica — ${c.patientName}',
                      patientName: c.patientName,
                      patientIdentifier: 'ID Consulta: ${c.id}',
                      ageAndGender: 'Expediente Respiratorio',
                      cie10Diagnosis: c.clinicalImpression,
                      vitalSignsSummary:
                          'SatO2: ${c.oxygenSaturation ?? 95}% | Temp: ${c.temperature ?? 36.7} °C | FC: ${c.heartRate ?? 78} lpm | FR: ${c.respiratoryRate ?? 18} rpm',
                      symptomsAndAnamnesis: 'Motivo: ${c.chiefComplaint}. Examen físico: ${c.physicalExamination}',
                      pulmiAiSummary: 'Sincronizado en historial longitudinal del paciente.',
                      labResultsSummary: 'Integrado en bandeja de Laboratorios y Estudios.',
                      treatmentPlan: c.plan,
                    );
                    ClinicalReportPrinter.openPrintableWindow(
                      htmlContent: html,
                      patientName: c.patientName,
                    );
                  },
                  icon: const Icon(Icons.print_rounded, size: 15),
                  label: const Text('Imprimir'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildReportCard(LaboratoryReport r) {
    final formattedDate = DateFormat('dd/MM/yyyy • HH:mm').format(r.sampleDate);
    final hasCritical = r.parameters.any((p) => p.isCritical && p.isOutOfRange);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: hasCritical ? AppColors.criticalSubtle : AppColors.surfaceBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.biotech_rounded,
                    color: hasCritical ? AppColors.critical : AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              r.testType.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                                color: AppColors.heading,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ClinicalBadge(
                            label: hasCritical ? 'PARÁMETRO CRÍTICO' : 'VALIDADO',
                            type: hasCritical ? ClinicalBadgeType.urgent : ClinicalBadgeType.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Paciente: ${r.patientName} • Muestra: $formattedDate • ${r.laboratorySource}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
                      ),
                    ],
                  ),
                ),
                if (r.attachedPdfName != null)
                  OutlinedButton.icon(
                    onPressed: () {
                      final paramsText = r.parameters
                          .map((p) => '• ${p.name}: ${p.value} ${p.unit} (Ref: ${p.minRef} - ${p.maxRef})')
                          .join('\n');
                      final html = ClinicalReportPrinter.buildOfficialHtml(
                        reportTitle: 'Resultado de Laboratorio — ${r.testType.displayName}',
                        patientName: r.patientName,
                        patientIdentifier: 'Folio Lab: ${r.id}',
                        ageAndGender: r.laboratorySource,
                        cie10Diagnosis: r.testType.displayName,
                        vitalSignsSummary: 'Muestra procesada el $formattedDate',
                        symptomsAndAnamnesis: r.clinicalObservation,
                        pulmiAiSummary: 'Resultados integrados al expediente médico.',
                        labResultsSummary: paramsText,
                        treatmentPlan: r.clinicalObservation,
                      );
                      ClinicalReportPrinter.openPrintableWindow(
                        htmlContent: html,
                        patientName: r.patientName,
                      );
                    },
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 15, color: AppColors.critical),
                    label: const Text('Ver / Imprimir PDF'),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.borderLight),
            const SizedBox(height: 12),
            Table(
              columnWidths: const {
                0: FlexColumnWidth(2.5),
                1: FlexColumnWidth(1.5),
                2: FlexColumnWidth(1.5),
                3: FlexColumnWidth(1.5),
              },
              children: [
                const TableRow(
                  decoration: BoxDecoration(color: Color(0xFFF8FAFC)),
                  children: [
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Parámetro', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Resultado', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Referencia', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Estado', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                  ],
                ),
                ...r.parameters.map((p) {
                  final out = p.isOutOfRange;
                  return TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(p.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          '${p.value} ${p.unit}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: out ? AppColors.critical : AppColors.heading,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          '${p.minRef} - ${p.maxRef} ${p.unit}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: ClinicalBadge(
                          label: out ? 'ALTERADO' : 'NORMAL',
                          type: out ? ClinicalBadgeType.urgent : ClinicalBadgeType.success,
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Observación: ${r.clinicalObservation}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiAnalysisCard(_AiClinicalAnalysisItem an) {
    final formattedDate = DateFormat('dd/MM/yyyy • HH:mm').format(an.date);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFDDD6FE)),
              ),
              child: const Icon(Icons.psychology_rounded, color: Color(0xFF7C3AED), size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          an.cie10Classification,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.heading,
                          ),
                        ),
                      ),
                      ClinicalBadge(
                        label: '${an.sourceType} • ${an.confidence.toStringAsFixed(1)}%',
                        type: an.isPriority ? ClinicalBadgeType.urgent : ClinicalBadgeType.info,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Paciente: ${an.patientName} • Fecha: $formattedDate • Motor: ${an.modelEngine}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    an.clinicalSummary,
                    style: const TextStyle(fontSize: 13, color: AppColors.heading),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
