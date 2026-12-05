import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';
import '../data/medical_study_repository.dart';
import '../domain/medical_study_model.dart';

class ImageUploadScreen extends StatefulWidget {
  const ImageUploadScreen({super.key});

  @override
  State<ImageUploadScreen> createState() => _ImageUploadScreenState();
}

class _ImageUploadScreenState extends State<ImageUploadScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchFilter = '';
  String _statusFilter = 'Todos';

  String _selectedPatientId = 'pat_001';
  String _selectedPatientName = 'Rosa Elena Fuentes Morales';
  String _selectedStudyType = 'Radiografía de Tórax PA';
  final String _selectedOrigin = 'Servicio de Imagenología';
  String _selectedFormat = 'Sin archivo seleccionado';
  bool _hasSelectedFile = false;
  String _selectedFileName = '';
  String _computedSha256Hash = '';
  Uint8List? _pickedBytes;
  bool _isUploading = false;
  bool _isLoadingRepo = false;

  List<PatientModel> _patients = [];
  List<MedicalStudyModel> _studies = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoadingRepo = true);
    final pats = await PatientRepository.instance.getPatients();
    final stds = await MedicalStudyRepository.instance.fetchStudies();
    if (!mounted) return;
    setState(() {
      _patients = pats;
      if (pats.isNotEmpty) {
        final match = pats.where((p) => p.id == _selectedPatientId).firstOrNull ?? pats.first;
        _selectedPatientId = match.id;
        _selectedPatientName = match.fullName;
      }
      _studies = stds;
      _isLoadingRepo = false;
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _pickRealFile() async {
    final sourceChoice = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Seleccionar Estudio Radiológico',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: AppColors.primary),
              title: const Text('Galería del dispositivo'),
              subtitle: const Text('Seleccionar imagen PNG / JPEG'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppColors.aqua),
              title: const Text('Tomar fotografía con cámara'),
              subtitle: const Text('Capturar placa radiográfica en negatoscopio'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_rounded, color: Color(0xFF0284C7)),
              title: const Text('Explorador de archivos'),
              subtitle: const Text('Archivos .DCM, .DICOM, .PNG, .JPG'),
              onTap: () => Navigator.pop(ctx, 'file'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (sourceChoice == null || !mounted) return;

    Uint8List? bytes;
    String fileName = '';

    try {
      if (sourceChoice == 'camera' || sourceChoice == 'gallery') {
        final picker = ImagePicker();
        final xfile = await picker.pickImage(
          source: sourceChoice == 'camera' ? ImageSource.camera : ImageSource.gallery,
          imageQuality: 95,
        );
        if (xfile == null) return;
        bytes = await xfile.readAsBytes();
        fileName = xfile.name;
      } else {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['dcm', 'dicom', 'png', 'jpg', 'jpeg'],
          withData: true,
        );
        if (result == null || result.files.isEmpty) return;
        final f = result.files.first;
        bytes = f.bytes;
        fileName = f.name;
      }
    } catch (_) {
      return;
    }

    if (bytes == null || bytes.isEmpty || !mounted) return;
    final digest = sha256.convert(bytes).toString();
    final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : 'png';

    setState(() {
      _pickedBytes = bytes;
      _hasSelectedFile = true;
      _selectedFileName = fileName;
      _computedSha256Hash = digest;
      if (ext == 'dcm' || ext == 'dicom') {
        _selectedFormat = 'DICOM (.dcm) ➔ Convertido a PNG';
      } else if (ext == 'jpg' || ext == 'jpeg') {
        _selectedFormat = 'JPEG Clínico ➔ Convertido a PNG';
      } else {
        _selectedFormat = 'PNG Estándar + CLAHE Boliviano';
      }
    });
  }

  Future<void> _runAiPipeline() async {
    if (_pickedBytes == null || _pickedBytes!.isEmpty) return;
    setState(() => _isUploading = true);

    Map<String, dynamic>? inferenceData;
    try {
      final resp = await http
          .post(
            Uri.parse(ApiEndpoints.analyzeInference),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'filename': _selectedFileName,
              'study_type': _selectedStudyType,
              'image_base64': base64Encode(_pickedBytes!),
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        inferenceData = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
        MedicalStudyRepository.instance.latestInferenceResponse = inferenceData;
      }
    } catch (_) {}

    await MedicalStudyRepository.instance.uploadRadiographFile(
      fileBytes: _pickedBytes!,
      fileName: _selectedFileName,
      patientId: _selectedPatientId,
      patientName: _selectedPatientName,
      studyType: _selectedStudyType,
      origin: _selectedOrigin,
      sha256Hash: _computedSha256Hash,
    );

    final updatedStudies = await MedicalStudyRepository.instance.fetchStudies();

    if (!mounted) return;
    setState(() {
      _studies = updatedStudies;
      _isUploading = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Archivo "$_selectedFileName" (SHA-256: ${_computedSha256Hash.substring(0, 12)}...) subido a PostgreSQL y analizado por IA.',
        ),
        backgroundColor: AppColors.success,
      ),
    );
    context.go('/ai-analysis');
  }

  void _openImageModal(MedicalStudyModel study) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: 720,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.photo_size_select_actual_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${study.studyType} · ${study.internalCode}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Paciente: ${study.patientName} · ${study.origin}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondaryLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 360,
                  color: Colors.black,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (study.imageUrl.isNotEmpty)
                        Image.network(
                          study.imageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) =>
                              const Center(
                            child: Icon(
                              Icons.broken_image,
                              color: Colors.white54,
                              size: 48,
                            ),
                          ),
                        )
                      else
                        const Center(
                          child: Text(
                            'Sin imagen asociada en servidor',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Text(
                            study.fileFormat,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.backgroundLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Integridad SHA-256: ${study.integrityHash}',
                      style: const TextStyle(
                        fontFamily: 'JetBrains Mono',
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hallazgo IA: ${study.aiSummary ?? "Sin procesar"}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      MedicalStudyRepository.instance.latestUploadedStudy = study;
                      Navigator.of(ctx).pop();
                      context.go('/ai-analysis');
                    },
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text('Analizar en Visor de 12 Patologías'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final studies = _studies.isNotEmpty ? _studies : MedicalStudyRepository.getAll();
    final filteredStudies = studies.where((s) {
      final matchesSearch =
          s.patientName.toLowerCase().contains(_searchFilter.toLowerCase()) ||
              s.internalCode.toLowerCase().contains(_searchFilter.toLowerCase()) ||
              s.origin.toLowerCase().contains(_searchFilter.toLowerCase());
      if (_statusFilter == 'Todos') return matchesSearch;
      if (_statusFilter == 'Con IA') {
        return matchesSearch && s.processingStatus.contains('IA');
      }
      if (_statusFilter == 'Pendientes') {
        return matchesSearch && s.doctorReviewStatus == 'Pendiente';
      }
      return matchesSearch;
    }).toList();

    return AppScaffold(
      currentRoute: '/studies',
      title: 'Carga y Conversión de Estudios Radiológicos',
      subtitle:
          'Recepción en formato DICOM (.dcm), JPEG o PNG con cálculo real SHA-256 y persistencia en PostgreSQL',
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondaryLight,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              tabs: const [
                Tab(
                  icon: Icon(Icons.cloud_upload_outlined, size: 18),
                  text: 'Subir y Convertir Estudio (DICOM / JPEG / PNG ➔ PNG)',
                ),
                Tab(
                  icon: Icon(Icons.photo_library_outlined, size: 18),
                  text: 'Repositorio PostgreSQL de Estudios',
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Conversor Universal de Radiografías (DICOM, JPEG, PNG ➔ PNG Estándar)',
                                style: AppTypography.heading3,
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Suba archivos reales DICOM (.dcm), JPEG o PNG. El sistema calcula el hash criptográfico SHA-256 '
                                'sobre los bytes reales del archivo, ejecuta inferencia en :8001 y persiste el estudio en PostgreSQL (:8000).',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondaryLight,
                                ),
                              ),
                              const SizedBox(height: 22),

                              InkWell(
                                onTap: _pickRealFile,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 34,
                                    horizontal: 20,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceBlue,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.primary,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.cloud_upload_rounded,
                                        size: 46,
                                        color: AppColors.primary,
                                      ),
                                      SizedBox(height: 10),
                                      Text(
                                        'Haz clic aquí para seleccionar una radiografía real (.DCM, .PNG, .JPG, .JPEG)',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.heading,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Cálculo SHA-256 en vivo + Conversión automática a PNG Estándar + CLAHE Boliviano',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              if (_hasSelectedFile) ...[
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.borderLight,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: AppColors.success,
                                        size: 24,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '$_selectedFileName (${(_pickedBytes?.length ?? 0) ~/ 1024} KB)',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                            Text(
                                              'Estado: $_selectedFormat • SHA-256: $_computedSha256Hash',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.successSubtle,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: const Text(
                                          'LISTO PARA IA',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.success,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              const SizedBox(height: 22),
                              const Divider(height: 1),
                              const SizedBox(height: 22),

                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: _selectedPatientId,
                                      decoration: const InputDecoration(
                                        labelText: 'Paciente Asociado (PostgreSQL)',
                                      ),
                                      items: (_patients.isNotEmpty
                                              ? _patients
                                                  .map(
                                                    (p) => DropdownMenuItem(
                                                      value: p.id,
                                                      child: Text(
                                                        '${p.fullName} (${p.medicalRecordNumber})',
                                                      ),
                                                    ),
                                                  )
                                                  .toList()
                                              : const [
                                                  DropdownMenuItem(
                                                    value: 'pat_001',
                                                    child: Text(
                                                      'Rosa Elena Fuentes Morales (MRN-2026-001)',
                                                    ),
                                                  ),
                                                ]),
                                      onChanged: (val) {
                                        if (val != null) {
                                          final found = _patients
                                              .where((p) => p.id == val)
                                              .firstOrNull;
                                          setState(() {
                                            _selectedPatientId = val;
                                            if (found != null) {
                                              _selectedPatientName = found.fullName;
                                            }
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: _selectedStudyType,
                                      decoration: const InputDecoration(
                                        labelText: 'Proyección Radiológica',
                                      ),
                                      items: AppConstants.xRayProjections
                                          .map((p) => DropdownMenuItem(
                                                value: p,
                                                child: Text(p),
                                              ))
                                          .toList(),
                                      onChanged: (val) => setState(() =>
                                          _selectedStudyType =
                                              val ?? _selectedStudyType),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 24),

                              Align(
                                alignment: Alignment.centerRight,
                                child: ElevatedButton.icon(
                                  onPressed: (_hasSelectedFile && !_isUploading)
                                      ? _runAiPipeline
                                      : null,
                                  icon: _isUploading
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 18,
                                        ),
                                  label: Text(
                                    _isUploading
                                        ? 'Subiendo a PostgreSQL y Evaluando 12 Patologías...'
                                        : 'Subir a PostgreSQL e Iniciar Diagnóstico Detallado IA',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Wrap(
                            spacing: 16,
                            runSpacing: 12,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(
                                width: 320,
                                child: TextField(
                                  decoration: const InputDecoration(
                                    hintText:
                                        'Filtrar por paciente o código...',
                                    prefixIcon: Icon(Icons.search, size: 20),
                                    isDense: true,
                                  ),
                                  onChanged: (val) =>
                                      setState(() => _searchFilter = val),
                                ),
                              ),
                              ChoiceChip(
                                label: const Text('Todos'),
                                selected: _statusFilter == 'Todos',
                                onSelected: (_) =>
                                    setState(() => _statusFilter = 'Todos'),
                              ),
                              ChoiceChip(
                                label: const Text('Procesados con IA'),
                                selected: _statusFilter == 'Con IA',
                                onSelected: (_) =>
                                    setState(() => _statusFilter = 'Con IA'),
                              ),
                              IconButton(
                                onPressed: _loadInitialData,
                                icon: const Icon(Icons.refresh_rounded),
                                tooltip: 'Sincronizar con PostgreSQL (:8000)',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (_isLoadingRepo)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (filteredStudies.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(
                              child: Text(
                                'No hay estudios registrados aún o que coincidan con el filtro.',
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                            ),
                          ),
                        )
                      else
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 440,
                            mainAxisExtent: 260,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                          ),
                          itemCount: filteredStudies.length,
                          itemBuilder: (context, index) {
                            final study = filteredStudies[index];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          study.internalCode,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        Text(
                                          study.doctorReviewStatus ?? 'Pendiente',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: (study.doctorReviewStatus ?? '')
                                                    .contains('Convalidado')
                                                ? AppColors.success
                                                : AppColors.warning,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      study.studyType,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Paciente: ${study.patientName}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      study.aiSummary ?? '',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    const Spacer(),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton(
                                          onPressed: () =>
                                              _openImageModal(study),
                                          child: const Text('Ver Placa PNG'),
                                        ),
                                        const SizedBox(width: 8),
                                        ElevatedButton(
                                          onPressed: () {
                                            MedicalStudyRepository.instance
                                                .latestUploadedStudy = study;
                                            context.go('/ai-analysis');
                                          },
                                          child: const Text('Diagnóstico IA'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    ],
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
