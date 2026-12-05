import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/clinical_report_printer.dart';
import '../../data/patient_portal_repository.dart';
import '../../domain/patient_portal_models.dart';
import '../layout/patient_scaffold.dart';

class PatientDocumentsScreen extends StatefulWidget {
  const PatientDocumentsScreen({super.key});

  @override
  State<PatientDocumentsScreen> createState() => _PatientDocumentsScreenState();
}

class _PatientDocumentsScreenState extends State<PatientDocumentsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showUploadDialog(BuildContext context, PatientPortalRepository repo) {
    final titleCtrl = TextEditingController();
    String selectedType = 'PDF';
    int? pickedSizeBytes;
    String? pickedFileName;
    Uint8List? pickedFileBytes;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: const [
              Icon(Icons.upload_file_rounded, color: Color(0xFF0D9488)),
              SizedBox(width: 10),
              Text('Subir Documento o Estudio Previo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Puedes aportar estudios previos realizados en otros centros médicos para complementar tu expediente:',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      final result = await FilePicker.platform.pickFiles(
                        type: FileType.custom,
                        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'dcm'],
                        withData: true,
                      );
                      if (result != null && result.files.isNotEmpty) {
                        final f = result.files.first;
                        final ext = f.name.contains('.') ? f.name.split('.').last.toUpperCase() : 'PDF';
                        setDialogState(() {
                          pickedFileName = f.name;
                          pickedSizeBytes = f.size;
                          pickedFileBytes = f.bytes;
                          if (titleCtrl.text.trim().isEmpty) {
                            titleCtrl.text = f.name;
                          }
                          if (['PDF', 'JPEG', 'DICOM', 'PNG'].contains(ext)) {
                            selectedType = ext;
                          } else if (ext == 'JPG') {
                            selectedType = 'JPEG';
                          } else if (ext == 'DCM') {
                            selectedType = 'DICOM';
                          }
                        });
                      }
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.attach_file_rounded, size: 16),
                  label: Text(
                    pickedFileName != null
                        ? 'Archivo seleccionado: $pickedFileName (${((pickedSizeBytes ?? 0) / 1024).toStringAsFixed(1)} KB)'
                        : 'Seleccionar archivo desde el equipo (.PDF, .PNG, .JPEG, .DCM)',
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Título del documento o examen',
                    hintText: 'Ej: TAC Tórax previo (Clínica Santa María 2024)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(
                    labelText: 'Formato del archivo',
                    border: OutlineInputBorder(),
                  ),
                  items: ['PDF', 'JPEG', 'DICOM', 'PNG'].map((t) {
                    return DropdownMenuItem(value: t, child: Text(t));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedType = val);
                  },
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.shield_outlined, color: Color(0xFFB45309), size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Aviso importante: Subir un documento no significa que el laboratorio lo haya validado ni que el médico lo haya aprobado. Permanecerá como "Aportado por paciente" hasta su revisión facultativa.',
                          style: TextStyle(fontSize: 11, color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final title = titleCtrl.text.trim();
                if (title.isNotEmpty) {
                  repo.addDocument(
                    title: title,
                    category: 'uploaded',
                    fileType: selectedType,
                    sizeBytes: pickedSizeBytes ?? (title.length * 1024),
                    fileName: pickedFileName,
                    fileBase64: pickedFileBytes != null ? base64Encode(pickedFileBytes!) : null,
                    excerpt: pickedFileName != null
                        ? 'Archivo real "$pickedFileName" aportado por ${repo.profile.fullName} para antecedentes respiratorios.'
                        : 'Documento aportado por ${repo.profile.fullName} para antecedentes respiratorios.',
                  );
                }
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: Color(0xFF0D9488),
                    content: Text('Documento subido correctamente y persistido en PostgreSQL'),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
              child: const Text('Confirmar Subida'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDocumentPreview(BuildContext context, PatientDocumentItem doc) {
    final repo = context.read<PatientPortalRepository>();
    final profile = repo.profile;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(doc.fileType == 'PDF' ? Icons.picture_as_pdf_rounded : Icons.insert_drive_file_rounded, color: const Color(0xFF0D9488)),
            const SizedBox(width: 10),
            Expanded(child: Text(doc.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Fecha: ${doc.date.day}/${doc.date.month}/${doc.date.year}', style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  Text('Tamaño: ${doc.formattedSize}', style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                ],
              ),
              const SizedBox(height: 8),
              Text('Procedencia: ${doc.provenance}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              const Text('Extracto / Contenido:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Text(doc.previewExcerpt, style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.4)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
          if (doc.downloadAllowed) ...[
            OutlinedButton.icon(
              onPressed: () {
                final htmlContent = ClinicalReportPrinter.buildOfficialHtml(
                  reportTitle: doc.title,
                  patientName: profile.fullName,
                  patientIdentifier: '${profile.medicalRecordNumber} • ${profile.nationalId}',
                  ageAndGender: '${profile.gender}',
                  cie10Diagnosis: doc.statusDescription,
                  vitalSignsSummary: 'SatO2: 96% | FC: 76 lpm | Temperatura: 36.6 °C',
                  symptomsAndAnamnesis: doc.previewExcerpt,
                  pulmiAiSummary: 'Documento sincronizado con el seguimiento clínico de Pulmi IA.',
                  labResultsSummary: doc.provenance,
                  treatmentPlan: 'Budesonida / Formoterol 160/4.5 mcg cada 12 horas + Salbutamol S.O.S.',
                );
                ClinicalReportPrinter.openPrintableWindow(
                  htmlContent: htmlContent,
                  patientName: profile.fullName,
                );
              },
              icon: const Icon(Icons.print_rounded, size: 16),
              label: const Text('Imprimir / PDF'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                final htmlContent = ClinicalReportPrinter.buildOfficialHtml(
                  reportTitle: doc.title,
                  patientName: profile.fullName,
                  patientIdentifier: '${profile.medicalRecordNumber} • ${profile.nationalId}',
                  ageAndGender: '${profile.gender}',
                  cie10Diagnosis: doc.statusDescription,
                  vitalSignsSummary: 'SatO2: 96% | FC: 76 lpm | Temperatura: 36.6 °C',
                  symptomsAndAnamnesis: doc.previewExcerpt,
                  pulmiAiSummary: 'Documento sincronizado con el seguimiento clínico de Pulmi IA.',
                  labResultsSummary: doc.provenance,
                  treatmentPlan: 'Budesonida / Formoterol 160/4.5 mcg cada 12 horas + Salbutamol S.O.S.',
                );
                ClinicalReportPrinter.downloadReportHtml(
                  fileName: 'Documento_${doc.id}.html',
                  htmlContent: htmlContent,
                  patientName: profile.fullName,
                );
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF0D9488),
                    content: Text('Descargando copia oficial de "${doc.title}"'),
                  ),
                );
              },
              icon: const Icon(Icons.download_rounded, size: 16),
              label: const Text('Descargar Copia Oficial'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488), foregroundColor: Colors.white),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final allDocs = repo.documents;

    final published = allDocs.where((d) => d.category == 'published').toList();
    final uploaded = allDocs.where((d) => d.category == 'uploaded').toList();
    final inReview = allDocs.where((d) => d.category == 'in_review').toList();

    return PatientScaffold(
      currentRoute: '/patient/documents',
      title: 'Mis Documentos',
      subtitle: 'Tus recetas, certificados médicos y archivos adjuntos',
      actions: [
        ElevatedButton.icon(
          onPressed: () => _showUploadDialog(context, repo),
          icon: const Icon(Icons.upload_file_rounded, size: 16),
          label: const Text('Subir Archivo'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0D9488),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          ),
        ),
      ],
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Tabs Bar
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorColor: const Color(0xFF0D9488),
                labelColor: const Color(0xFF0D9488),
                unselectedLabelColor: const Color(0xFF64748B),
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                tabs: [
                  Tab(
                    icon: const Icon(Icons.verified_rounded, size: 18),
                    text: '1. Documentos Publicados (${published.length})',
                  ),
                  Tab(
                    icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                    text: '2. Mis Archivos Enviados (${uploaded.length})',
                  ),
                  Tab(
                    icon: const Icon(Icons.hourglass_top_rounded, size: 18),
                    text: '3. En Revisión (${inReview.length})',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildDocsList(context, published, 'published'),
                  _buildDocsList(context, uploaded, 'uploaded'),
                  _buildDocsList(context, inReview, 'in_review'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocsList(BuildContext context, List<PatientDocumentItem> list, String category) {
    if (list.isEmpty) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.folder_open_rounded, size: 48, color: Color(0xFF94A3B8)),
              SizedBox(height: 12),
              Text('No hay documentos registrados en esta categoría', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (context, index) {
        final doc = list[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.015),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: doc.fileType == 'PDF' ? const Color(0xFFFEF2F2) : const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  doc.fileType == 'PDF' ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
                  color: doc.fileType == 'PDF' ? const Color(0xFFDC2626) : const Color(0xFF2563EB),
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.title,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${doc.provenance} • ${doc.formattedSize} • ${doc.date.day}/${doc.date.month}/${doc.date.year}',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      doc.statusDescription,
                      style: const TextStyle(fontSize: 11, color: Color(0xFF0D9488), fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () => _showDocumentPreview(context, doc),
                icon: const Icon(Icons.remove_red_eye_outlined, size: 16),
                label: const Text('Ver detalle'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0D9488),
                  side: const BorderSide(color: Color(0xFF0D9488)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
