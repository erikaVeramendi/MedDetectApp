import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/clinical_report_printer.dart';
import '../../data/patient_portal_repository.dart';
import '../../domain/patient_portal_models.dart';
import '../assistant/meddetect_assistant_provider.dart';
import '../layout/patient_scaffold.dart';

class PatientStudiesScreen extends StatefulWidget {
  const PatientStudiesScreen({super.key});

  @override
  State<PatientStudiesScreen> createState() => _PatientStudiesScreenState();
}

class _PatientStudiesScreenState extends State<PatientStudiesScreen> {
  PatientStudyItem? _selectedStudy;
  String _filterTab = 'all'; // 'all', 'available', 'pending'

  // Image viewer interactive controls
  final TransformationController _transformationController = TransformationController();
  double _zoomLevel = 1.0;
  bool _showGradCam = false;
  final double _gradCamOpacity = 0.55;

  @override
  void initState() {
    super.initState();
    final studies = context.read<PatientPortalRepository>().studies;
    if (studies.isNotEmpty) {
      _selectedStudy = studies.first;
    }
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  void _zoomIn() {
    setState(() {
      _zoomLevel = (_zoomLevel + 0.25).clamp(1.0, 3.5);
      _transformationController.value = Matrix4.diagonal3Values(_zoomLevel, _zoomLevel, 1.0);
    });
  }

  void _zoomOut() {
    setState(() {
      _zoomLevel = (_zoomLevel - 0.25).clamp(1.0, 3.5);
      _transformationController.value = Matrix4.diagonal3Values(_zoomLevel, _zoomLevel, 1.0);
    });
  }

  void _resetZoom() {
    setState(() {
      _zoomLevel = 1.0;
      _transformationController.value = Matrix4.identity();
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final assistant = context.watch<MedDetectAssistantProvider>();
    final allStudies = repo.studies;

    final filteredStudies = allStudies.where((s) {
      if (_filterTab == 'available') return s.status == StudyStatus.informeDisponible;
      if (_filterTab == 'pending') return s.status != StudyStatus.informeDisponible;
      return true;
    }).toList();

    return PatientScaffold(
      currentRoute: '/patient/studies',
      title: 'Mis Estudios',
      subtitle: 'Revisa tus radiografías e informes médicos disponibles',
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWideBody = constraints.maxWidth >= 920;
          final isCompact = constraints.maxWidth < 540;
          if (isWideBody) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 360,
                    child: SingleChildScrollView(
                      child: _buildStudiesListColumn(filteredStudies, allStudies),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: _selectedStudy != null
                        ? _buildStudyDetailView(context, _selectedStudy!, assistant)
                        : const Center(child: Text('Selecciona un estudio para consultar su informe')),
                  ),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: EdgeInsets.all(isCompact ? 14 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildStudiesListColumn(filteredStudies, allStudies),
                if (_selectedStudy != null) ...[
                  const SizedBox(height: 20),
                  _buildStudyDetailView(context, _selectedStudy!, assistant),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStudiesListColumn(List<PatientStudyItem> list, List<PatientStudyItem> all) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Estudios en tu Expediente',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 12),

          // Filter Segment Tabs
          Row(
            children: [
              _buildFilterTab('all', 'Todos (${all.length})'),
              const SizedBox(width: 6),
              _buildFilterTab('available', 'Disponibles (${all.where((s) => s.status == StudyStatus.informeDisponible).length})'),
              const SizedBox(width: 6),
              _buildFilterTab('pending', 'En revisión (${all.where((s) => s.status != StudyStatus.informeDisponible).length})'),
            ],
          ),

          const SizedBox(height: 16),

          // Studies Card List
          ...list.map((study) {
            final isSelected = _selectedStudy?.id == study.id;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () {
                  setState(() {
                    _selectedStudy = study;
                    _resetZoom();
                  });
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFF0FDFA) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? const Color(0xFF0D9488) : const Color(0xFFE2E8F0),
                      width: isSelected ? 1.6 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            study.code,
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: study.status.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(study.status.icon, size: 12, color: study.status.color),
                                const SizedBox(width: 4),
                                Text(
                                  study.status.displayName,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: study.status.color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        study.title,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${study.modality} • ${study.department}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.event_rounded, size: 13, color: Color(0xFF94A3B8)),
                          const SizedBox(width: 4),
                          Text(
                            study.performedDate != null
                                ? 'Realizado el ${study.performedDate!.day}/${study.performedDate!.month}/${study.performedDate!.year}'
                                : 'Solicitado el ${study.requestedDate.day}/${study.requestedDate.month}/${study.requestedDate.year}',
                            style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFilterTab(String id, String label) {
    final isSelected = _filterTab == id;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _filterTab = id),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF0D9488) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStudyDetailView(BuildContext context, PatientStudyItem study, MedDetectAssistantProvider assistant) {
    final isAvailable = study.status == StudyStatus.informeDisponible;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Study Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(study.code, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                          ),
                          const SizedBox(width: 8),
                          Text(study.modality, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        study.title,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                      ),
                      Text(study.department, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: study.status.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: study.status.color.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(study.status.icon, size: 14, color: study.status.color),
                      const SizedBox(width: 6),
                      Text(
                        study.status.displayName,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: study.status.color),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // IF STUDY IS NOT YET AUTHORIZED: Show strictly the rule-based status explanation
            if (!isAvailable) ...[
              _buildPendingStudyNotice(study),
            ] else ...[
              // IMAGE VIEWER (if authorized)
              if (study.isImageAuthorized) ...[
                _buildImageViewerSection(study),
                const SizedBox(height: 20),
              ],

              // OFFICIAL MEDICAL REPORT
              if (study.medicalReport != null) ...[
                _buildMedicalReportCard(study),
                const SizedBox(height: 20),
              ],

              // LAB RESULTS TABLE (if applicable)
              if (study.labFindings.isNotEmpty) ...[
                _buildLabFindingsTable(study),
                const SizedBox(height: 20),
              ],

              // AI ANALYSIS & SIMPLE LANGUAGE EXPLANATION (Authorized)
              if (study.aiAnalysisAuthorized) ...[
                _buildAiExplanationCard(study, assistant),
                const SizedBox(height: 20),
              ],

              // ACTIONS ROW: Download PDF & Ask Assistant
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  if (study.canDownloadPdf)
                    ElevatedButton.icon(
                      onPressed: () {
                        final profile = context.read<PatientPortalRepository>().profile;
                        final htmlContent = ClinicalReportPrinter.buildOfficialHtml(
                          reportTitle: 'Informe Oficial de Estudio — ${study.title} (${study.code})',
                          patientName: profile.fullName,
                          patientIdentifier: '${profile.medicalRecordNumber} • CI: ${profile.nationalId}',
                          ageAndGender: '${profile.age} años • ${profile.gender}',
                          cie10Diagnosis: '${study.modality} (${study.department})',
                          vitalSignsSummary: 'Estado del estudio: ${study.status.displayName}',
                          symptomsAndAnamnesis: study.medicalReport ?? 'Informe clínico validado en plataforma.',
                          pulmiAiSummary: study.aiSimpleLanguageExplanation ??
                              study.aiFindings ??
                              'Explicación asistida por IA validada por médico tratante.',
                          labResultsSummary: study.labFindings.isEmpty
                              ? 'Modalidad: ${study.modality} • Código: ${study.code}'
                              : study.labFindings
                                  .map((f) => '${f.testName}: ${f.result} ${f.unit} (Ref: ${f.referenceRange})')
                                  .join(' | '),
                          treatmentPlan: 'Autorizado por: ${study.publishedBy ?? "Dra. Camila Valenzuela"}. Continúe controles médicos programados.',
                          doctorName: study.publishedBy ?? 'Dra. Camila Valenzuela',
                        );
                        ClinicalReportPrinter.downloadHtmlReport(
                          fileName: '${study.code}_${profile.medicalRecordNumber}.html',
                          htmlContent: htmlContent,
                          patientName: profile.fullName,
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFF0D9488),
                            content: Text('Informe oficial ${study.code} descargado exitosamente.'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Descargar Informe Oficial (PDF)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      assistant.openPanel();
                      assistant.sendMessage('Explícame los términos médicos de mi estudio ${study.code} en palabras sencillas');
                    },
                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Color(0xFF0D9488)),
                    label: const Text('Preguntar al Asistente MedDetect'),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF0D9488)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPendingStudyNotice(PatientStudyItem study) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: study.status.color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(study.status.icon, color: study.status.color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Estado actual: ${study.status.displayName}',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: study.status.color),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Solicitud ingresada el ${study.requestedDate.day}/${study.requestedDate.month}/${study.requestedDate.year}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 16),
          const Text(
            'Política de Publicación y Protección de Información:',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 6),
          const Text(
            'En cumplimiento del protocolo de seguridad clínica de MedDetect, los resultados intermedios de laboratorio y los análisis preliminares de Inteligencia Artificial no se hacen públicos hasta haber completado la validación técnica y la autorización formal por el facultativo responsable.\n\nUna vez autorizada la publicación por tu médico tratante, recibirás una notificación automática y podrás revisar el informe definitivo y la explicación detallada desde esta misma pantalla.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF475569), height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _buildImageViewerSection(PatientStudyItem study) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A), // Dark DICOM Viewer Background
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Toolbar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: const Color(0xFF1E293B),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.remove_red_eye_rounded, size: 16, color: Color(0xFF2DD4BF)),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Visor Radiológico Digital Autorizado',
                        style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    // Grad-CAM toggle button
                    if (study.hasGradCam) ...[
                      FilterChip(
                        label: const Text('Mapa IA (Grad-CAM)', style: TextStyle(fontSize: 11)),
                        selected: _showGradCam,
                        selectedColor: const Color(0xFF0D9488),
                        checkmarkColor: Colors.white,
                        labelStyle: TextStyle(color: _showGradCam ? Colors.white : const Color(0xFFCBD5E1)),
                        backgroundColor: const Color(0xFF334155),
                        onSelected: (val) => setState(() => _showGradCam = val),
                      ),
                      const SizedBox(width: 6),
                    ],
                    IconButton(
                      icon: const Icon(Icons.zoom_in_rounded, color: Colors.white, size: 20),
                      tooltip: 'Acercar imagen',
                      onPressed: _zoomIn,
                    ),
                    IconButton(
                      icon: const Icon(Icons.zoom_out_rounded, color: Colors.white, size: 20),
                      tooltip: 'Alejar imagen',
                      onPressed: _zoomOut,
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
                      tooltip: 'Restablecer vista',
                      onPressed: _resetZoom,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Interactive Canvas (100% Real Radiograph + Grad-CAM from Core API)
          SizedBox(
            height: 380,
            child: Builder(
              builder: (context) {
                final rawImgUrl = study.imageUrl?.trim() ?? '';
                final resolvedImageUrl = rawImgUrl.isEmpty
                    ? ''
                    : (rawImgUrl.startsWith('http') || rawImgUrl.startsWith('data:')
                        ? rawImgUrl
                        : 'http://localhost:8000${rawImgUrl.startsWith('/') ? '' : '/'}$rawImgUrl');
                final rawGradUrl = study.gradCamUrl?.trim() ?? '';
                final resolvedGradCamUrl = rawGradUrl.isEmpty
                    ? ''
                    : (rawGradUrl.startsWith('http') || rawGradUrl.startsWith('data:')
                        ? rawGradUrl
                        : 'http://localhost:8000${rawGradUrl.startsWith('/') ? '' : '/'}$rawGradUrl');

                if (resolvedImageUrl.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Este estudio no tiene archivo de imagen radiológica adjunto en el servidor.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                      ),
                    ),
                  );
                }

                return Stack(
                  alignment: Alignment.center,
                  children: [
                    InteractiveViewer(
                      transformationController: _transformationController,
                      minScale: 1.0,
                      maxScale: 4.0,
                      child: Center(
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Image.network(
                              resolvedImageUrl,
                              fit: BoxFit.contain,
                              height: 350,
                              errorBuilder: (ctx, err, st) => const Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'Cargando radiografía autorizada desde Core API (:8000)...',
                                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                                ),
                              ),
                            ),
                            if (_showGradCam && resolvedGradCamUrl.isNotEmpty)
                              Opacity(
                                opacity: _gradCamOpacity,
                                child: Image.network(
                                  resolvedGradCamUrl,
                                  fit: BoxFit.contain,
                                  height: 350,
                                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (_showGradCam)
                      Positioned(
                        bottom: 12,
                        right: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFF2DD4BF)),
                          ),
                          child: Text(
                            study.aiFindings ?? 'Mapa térmico Grad-CAM generado por motor IA (:8001)',
                            style: const TextStyle(
                              color: Color(0xFF2DD4BF),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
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

  Widget _buildMedicalReportCard(PatientStudyItem study) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.description_rounded, color: Color(0xFF0D9488), size: 20),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Informe Médico Radiológico Publicado',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                    ),
                  ),
                ],
              ),
              if (study.publishedDate != null)
                Text(
                  'Publicado el ${study.publishedDate!.day}/${study.publishedDate!.month}/${study.publishedDate!.year}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF10B981), fontWeight: FontWeight.bold),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            study.medicalReport!,
            style: const TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.5),
          ),
          if (study.publishedBy != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.verified_rounded, size: 15, color: Color(0xFF0D9488)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Autorizado por: ${study.publishedBy}',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLabFindingsTable(PatientStudyItem study) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.table_chart_rounded, color: Color(0xFF2563EB), size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Parámetros Cuantitativos de Laboratorio',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Table(
            border: TableBorder.all(color: const Color(0xFFE2E8F0), width: 1),
            children: [
              TableRow(
                decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
                children: const [
                  Padding(padding: EdgeInsets.all(8), child: Text('Parámetro', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5))),
                  Padding(padding: EdgeInsets.all(8), child: Text('Resultado', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5))),
                  Padding(padding: EdgeInsets.all(8), child: Text('Rango Referencia', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5))),
                  Padding(padding: EdgeInsets.all(8), child: Text('Unidad', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5))),
                ],
              ),
              ...study.labFindings.map((f) {
                return TableRow(
                  children: [
                    Padding(padding: const EdgeInsets.all(8), child: Text(f.testName, style: const TextStyle(fontSize: 11.5))),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        f.result,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: f.isAbnormal ? const Color(0xFFDC2626) : const Color(0xFF1E293B),
                        ),
                      ),
                    ),
                    Padding(padding: const EdgeInsets.all(8), child: Text(f.referenceRange, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)))),
                    Padding(padding: const EdgeInsets.all(8), child: Text(f.unit, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)))),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAiExplanationCard(PatientStudyItem study, MedDetectAssistantProvider assistant) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDFA), // Light teal container
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF99F6E4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome, color: Color(0xFF0D9488), size: 20),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Explicación en Lenguaje Sencillo (Asistida por IA)',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF0F766E)),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFCCFBF1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Revisado clínicamente', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            study.aiSimpleLanguageExplanation ?? 'Este estudio no cuenta con texto explicativo disponible.',
            style: const TextStyle(fontSize: 13, color: Color(0xFF134E4A), height: 1.45),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCCFBF1)),
            ),
            child: Row(
              children: const [
                Icon(Icons.shield_outlined, size: 16, color: Color(0xFF0D9488)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Aviso ético: El procesamiento de IA es una herramienta de soporte explicativo autorizada por tu médico. No constituye por sí sola un diagnóstico independiente.',
                    style: TextStyle(fontSize: 10.5, color: Color(0xFF0F766E)),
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

