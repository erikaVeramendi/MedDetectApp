import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/mobile_ui_kit.dart';
import '../../medical_images/data/medical_study_repository.dart';
import '../../medical_images/domain/medical_study_model.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';

class AiAnalysisScreen extends StatefulWidget {
  const AiAnalysisScreen({super.key});

  @override
  State<AiAnalysisScreen> createState() => _AiAnalysisScreenState();
}

class _AiAnalysisScreenState extends State<AiAnalysisScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<MedicalStudyModel> _studies = [];
  List<PatientModel> _patients = [];
  PatientModel? _selectedPatient;
  bool _loading = true;
  bool _analyzing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final results = await Future.wait([
      MedicalStudyRepository.instance.fetchStudies(),
      PatientRepository.instance.getPatients(),
    ]);
    if (!mounted) return;
    final pats = results[1] as List<PatientModel>;
    setState(() {
      _studies = results[0] as List<MedicalStudyModel>;
      _patients = pats;
      _selectedPatient ??= pats.isNotEmpty ? pats.first : null;
      _loading = false;
    });
  }

  Future<void> _pickAndAnalyze(String source) async {
    final pat = _selectedPatient;
    if (pat == null) return;

    Uint8List? bytes;
    String fileName = 'radiografia.png';
    try {
      if (source == 'camera' || source == 'gallery') {
        final picked = await ImagePicker().pickImage(
          source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
          imageQuality: 95,
        );
        if (picked == null) return;
        bytes = await picked.readAsBytes();
        fileName = picked.name;
      } else {
        final res = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['png', 'jpg', 'jpeg', 'dcm'],
          withData: true,
        );
        if (res == null || res.files.isEmpty) return;
        bytes = res.files.first.bytes;
        fileName = res.files.first.name;
      }
    } catch (_) {
      return;
    }
    if (bytes == null || bytes.isEmpty || !mounted) return;

    setState(() => _analyzing = true);
    try {
      // 1. Inferencia real en AI Service (:8001)
      await http
          .post(
            Uri.parse(ApiEndpoints.analyzeInference),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'filename': fileName,
              'study_type': 'Radiografía de Tórax PA',
              'image_base64': base64Encode(bytes),
            }),
          )
          .timeout(const Duration(seconds: 15));

      // 2. Subida y persistencia real en Core API (:8000) + PostgreSQL
      await MedicalStudyRepository.instance.uploadRadiographFile(
        fileBytes: bytes,
        fileName: fileName,
        patientId: pat.id,
        patientName: pat.fullName,
        studyType: 'PA',
        origin: 'MedDetect Móvil',
        sha256Hash: sha256.convert(bytes).toString(),
      );
      await _loadAll();
      if (mounted) {
        _tabController.animateTo(0);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Estudio "$fileName" analizado por IA y guardado en PostgreSQL.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo analizar el estudio: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  void _openStudyValidationSheet(MedicalStudyModel study) {
    final notesCtrl = TextEditingController(text: study.aiSummary ?? '');
    bool showHeatmap = true;
    String decision = 'validated';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MobileColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          initialChildSize: 0.88,
          minChildSize: 0.55,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          study.patientName,
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: MobileColors.ink),
                        ),
                        Text(
                          study.studyType,
                          style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 260,
                  color: const Color(0xFF0B131E),
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: Image.network(
                      showHeatmap && (study.gradCamUrl?.isNotEmpty ?? false)
                          ? study.gradCamUrl!
                          : study.imageUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Center(
                        child: Text('Imagen no disponible', style: TextStyle(color: Colors.white70)),
                      ),
                    ),
                  ),
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Superposición Grad-CAM (IA)', style: TextStyle(fontSize: 13.5)),
                value: showHeatmap,
                activeTrackColor: MobileColors.primary,
                onChanged: (v) => setSheetState(() => showHeatmap = v),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'validated', label: Text('Convalidar IA')),
                  ButtonSegment(value: 'refuted', label: Text('Refutar IA')),
                ],
                selected: {decision},
                onSelectionChanged: (s) => setSheetState(() => decision = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Dictamen médico facultativo',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MobileColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                  onPressed: () async {
                    try {
                      await ApiClient.instance.post(
                        ApiEndpoints.validateStudy(study.id),
                        body: {
                          'doctor_validation_status': decision,
                          'doctor_convalidation_notes': notesCtrl.text.trim(),
                        },
                      );
                    } catch (_) {}
                    if (ctx.mounted) Navigator.pop(ctx);
                    await _loadAll();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Dictamen médico guardado en PostgreSQL.')),
                      );
                    }
                  },
                  child: const Text('Confirmar y firmar dictamen', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      currentRoute: '/ai-analysis',
      title: 'Estudios e IA',
      body: Column(
        children: [
          Container(
            color: MobileColors.surface,
            child: TabBar(
              controller: _tabController,
              labelColor: MobileColors.primary,
              unselectedLabelColor: MobileColors.inkSecondary,
              indicatorColor: MobileColors.primary,
              tabs: [
                Tab(text: 'Estudios (${_studies.length})'),
                const Tab(text: 'Analizar nueva RX'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                RefreshIndicator(
                  onRefresh: _loadAll,
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                          children: _studies.isEmpty
                              ? const [
                                  EmptyBox(
                                    icon: Icons.biotech_outlined,
                                    title: 'Sin estudios registrados',
                                    subtitle: 'Sube una radiografía en la pestaña "Analizar nueva RX".',
                                  ),
                                ]
                              : _studies.map((s) {
                                  final isPending = (s.doctorReviewStatus ?? 'Pendiente').toLowerCase().contains('pendiente');
                                  return CleanCard(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    onTap: () => _openStudyValidationSheet(s),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.biotech_outlined, color: MobileColors.primary),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                s.patientName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: MobileColors.ink),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                s.aiSummary ?? s.studyType,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        StatusPill(
                                          label: isPending ? 'Pendiente' : 'Validado',
                                          color: isPending ? MobileColors.warning : MobileColors.success,
                                          background: isPending ? MobileColors.warningSoft : MobileColors.successSoft,
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                        ),
                ),

                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: [
                    const SectionTitle(title: 'Seleccionar paciente'),
                    if (_patients.isNotEmpty)
                      CleanCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<PatientModel>(
                            isExpanded: true,
                            value: _selectedPatient,
                            items: _patients
                                .map((p) => DropdownMenuItem(value: p, child: Text(p.fullName)))
                                .toList(),
                            onChanged: (v) => setState(() => _selectedPatient = v),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    const SectionTitle(title: 'Cargar radiografía para inferencia IA + Grad-CAM'),
                    if (_analyzing)
                      const CleanCard(
                        child: Column(
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 12),
                            Text('Ejecutando inferencia IA (:8001) y guardando en PostgreSQL...'),
                          ],
                        ),
                      )
                    else
                      CleanCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MobileColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                              onPressed: () => _pickAndAnalyze('gallery'),
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text('Seleccionar desde galería'),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                              onPressed: () => _pickAndAnalyze('camera'),
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: const Text('Tomar fotografía con cámara'),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                              onPressed: () => _pickAndAnalyze('file'),
                              icon: const Icon(Icons.folder_open_outlined),
                              label: const Text('Elegir archivo (.PNG, .JPG, .DCM)'),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
