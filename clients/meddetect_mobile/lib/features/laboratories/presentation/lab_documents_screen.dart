import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/lab_order_repository.dart';
import '../domain/lab_order_model.dart';

class LabDocumentsScreen extends StatefulWidget {
  const LabDocumentsScreen({super.key});

  @override
  State<LabDocumentsScreen> createState() => _LabDocumentsScreenState();
}

class _LabDocumentsScreenState extends State<LabDocumentsScreen> {
  String? _selectedDocId;
  String _statusFilter = 'Todos';

  @override
  Widget build(BuildContext context) {
    final labRepo = context.watch<LabOrderRepository>();
    final allOrders = labRepo.orders;

    // Gather all documents with their associated order
    final docList = <Map<String, dynamic>>[];
    for (final o in allOrders) {
      for (final d in o.documents) {
        if (_statusFilter == 'Todos' || d.status == _statusFilter) {
          docList.add({
            'order': o,
            'doc': d,
          });
        }
      }
    }

    // Add sample documents if list is small to ensure rich demonstration
    if (docList.isEmpty) {
      final sampleDoc = LabDocumentItem(
        id: 'doc_default_01',
        fileName: 'Gasometria_Arterial_Morales_Carlos.pdf',
        fileSize: '412 KB',
        format: 'PDF',
        uploadedAt: DateTime.now().subtract(const Duration(hours: 2)),
        uploadedBy: 'Tec. Manuel González',
        status: 'Pendiente de revisión',
      );
      docList.add({
        'order': allOrders.first,
        'doc': sampleDoc,
      });
    }

    final activeDoc = docList.firstWhere(
      (item) => (item['doc'] as LabDocumentItem).id == _selectedDocId,
      orElse: () => docList.first,
    );
    final activeDocItem = activeDoc['doc'] as LabDocumentItem;
    final activeOrder = activeDoc['order'] as LabStudyOrder;

    return AppScaffold(
      currentRoute: '/lab/documents',
      title: 'Documentos e Informes de Laboratorio',
      subtitle: 'Carga, custodia privada, previsualización y trazabilidad de informes diagnósticos',
      actions: [
        ElevatedButton.icon(
          onPressed: () => _showUploadDocumentDialog(context),
          icon: const Icon(Icons.cloud_upload_outlined, size: 16),
          label: const Text('Subir Informe PDF'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ],
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Filter and Security Notice
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, color: Color(0xFF0D9488), size: 18),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Almacenamiento Clínico Privado: Los informes están encriptados y auditados. La carga de un PDF no convalida automáticamente los resultados sin revisión.',
                      style: TextStyle(fontSize: 12, color: AppColors.heading, fontWeight: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(width: 16),
                  DropdownButton<String>(
                    value: _statusFilter,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'Todos', child: Text('Todos los estados')),
                      DropdownMenuItem(value: 'Pendiente de revisión', child: Text('Pendiente de revisión')),
                      DropdownMenuItem(value: 'Aceptado', child: Text('Aceptados')),
                      DropdownMenuItem(value: 'Rechazado', child: Text('Rechazados')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _statusFilter = v);
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Split View: Document List on Left, Interactive Preview on Right
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Documents Table
                  Expanded(
                    flex: 6,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ListView.separated(
                          itemCount: docList.length,
                          separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.border),
                          itemBuilder: (context, idx) {
                            final item = docList[idx];
                            final doc = item['doc'] as LabDocumentItem;
                            final order = item['order'] as LabStudyOrder;
                            final isSelected = doc.id == activeDocItem.id;

                            Color statusColor = const Color(0xFF7C3AED);
                            Color statusBg = const Color(0xFFF3E8FF);
                            if (doc.status == 'Aceptado') {
                              statusColor = const Color(0xFF16A34A);
                              statusBg = const Color(0xFFDCFCE7);
                            } else if (doc.status == 'Rechazado') {
                              statusColor = const Color(0xFFDC2626);
                              statusBg = const Color(0xFFFEE2E2);
                            }

                            return ListTile(
                              selected: isSelected,
                              selectedTileColor: AppColors.surfaceBlue.withValues(alpha: 0.5),
                              leading: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFDC2626), size: 20),
                              ),
                              title: Text(
                                doc.fileName,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.heading),
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${order.requestCode} • ${order.patientName} (${order.patientClinicalId}) • ${doc.fileSize}',
                                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                ),
                              ),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: statusBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  doc.status,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: statusColor),
                                ),
                              ),
                              onTap: () {
                                setState(() {
                                  _selectedDocId = doc.id;
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Interactive Document Previewer
                  Expanded(
                    flex: 5,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.preview_rounded, color: AppColors.primary, size: 20),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Previsualización de Documento',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.heading),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.download_rounded, color: AppColors.textSecondary, size: 18),
                                tooltip: 'Descargar con autorización',
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Descargando copia auditada de ${activeDocItem.fileName}')),
                                  );
                                },
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),
                          const Divider(height: 1, color: AppColors.border),
                          const SizedBox(height: 14),

                          // Document metadata
                          Text(activeDocItem.fileName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                          const SizedBox(height: 4),
                          Text('Estudio: ${activeOrder.requestCode} — ${activeOrder.studyName}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          Text('Paciente: ${activeOrder.patientName} (ID: ${activeOrder.patientClinicalId})', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          Text('Cargado por: ${activeDocItem.uploadedBy} • Formato: ${activeDocItem.format}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),

                          if (activeDocItem.rejectionReason != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Motivo de rechazo: ${activeDocItem.rejectionReason}',
                                style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626), fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],

                          const SizedBox(height: 14),

                          // Embedded PDF Mock Viewer
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Center(
                                      child: Column(
                                        children: [
                                          const Text(
                                            'LABORATORIO CLÍNICO Y BIOQUÍMICA CENTRAL',
                                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 0.5),
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 2),
                                          Text('INFORME ANALÍTICO OFICIAL #${activeOrder.requestCode}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                          const SizedBox(height: 12),
                                          const Divider(color: AppColors.border),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text('PACIENTE: ${activeOrder.patientName.toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                                    Text('IDENTIFICADOR: ${activeOrder.patientClinicalId}', style: const TextStyle(fontSize: 11.5)),
                                    Text('PROCEDENCIA: ${activeOrder.source}', style: const TextStyle(fontSize: 11.5)),
                                    const SizedBox(height: 12),
                                    const Text('MEDICIONES REPORTADAS POR EL ANALIZADOR:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                                    const SizedBox(height: 6),
                                    ...activeOrder.parameters.map((p) => Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 3),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(p.name, style: const TextStyle(fontSize: 11.5)),
                                              Text('${p.value} ${p.unit}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                                            ],
                                          ),
                                        )),
                                    const SizedBox(height: 16),
                                    const Divider(color: AppColors.border),
                                    const SizedBox(height: 8),
                                    const Text('SELLO TÉCNICO:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
                                    const Text('Firma Electrónica Avanzada: Tec. Manuel González • LAB-44120-CH', style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Actions: Accept, Reject with Reason
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _showRejectDialog(context, activeOrder, activeDocItem),
                                  icon: const Icon(Icons.cancel_outlined, size: 16, color: Color(0xFFDC2626)),
                                  label: const Text('Rechazar Documento', style: TextStyle(color: Color(0xFFDC2626))),
                                  style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFDC2626))),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    labRepo.updateDocumentStatus(activeOrder.id, activeDocItem.id, 'Aceptado', null);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Documento ${activeDocItem.fileName} marcado como Aceptado.')),
                                    );
                                  },
                                  icon: const Icon(Icons.check_circle_outline, size: 16),
                                  label: const Text('Aceptar Documento'),
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showUploadDocumentDialog(BuildContext context) {
    final fileNameCtrl = TextEditingController(text: 'Informe_Analitico_Estudio.pdf');
    final repo = context.read<LabOrderRepository>();
    final allOrders = repo.orders;
    String selectedOrderId = allOrders.first.id;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Carga de Informe o Documento PDF', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedOrderId,
                  decoration: const InputDecoration(labelText: 'Asociar a Estudio / Paciente *', border: OutlineInputBorder()),
                  items: allOrders.take(10).map((o) {
                    return DropdownMenuItem(value: o.id, child: Text('${o.requestCode} — ${o.patientName}'));
                  }).toList(),
                  onChanged: (v) => selectedOrderId = v ?? selectedOrderId,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: fileNameCtrl,
                  decoration: const InputDecoration(labelText: 'Nombre del Archivo PDF *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.info_outline, color: AppColors.textSecondary, size: 18),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'El archivo se subirá al almacenamiento privado clínico con validación criptográfica anti-duplicados.',
                          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () {
                final newDoc = LabDocumentItem(
                  id: 'doc_${DateTime.now().millisecondsSinceEpoch}',
                  fileName: fileNameCtrl.text.trim(),
                  fileSize: '520 KB',
                  format: 'PDF',
                  uploadedAt: DateTime.now(),
                  uploadedBy: 'Tec. Manuel González',
                  status: 'Pendiente de revisión',
                );
                repo.addDocument(selectedOrderId, newDoc);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Documento subido y asociado correctamente al estudio.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Subir y Asociar', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showRejectDialog(BuildContext context, LabStudyOrder order, LabDocumentItem doc) {
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Registrar Motivo de Rechazo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Indique por qué el archivo no es válido (ej. ilegible, datos truncados, no corresponde al paciente, firma ausente).',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Motivo de rechazo *', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () {
                if (reasonCtrl.text.isEmpty) return;
                context.read<LabOrderRepository>().updateDocumentStatus(order.id, doc.id, 'Rechazado', reasonCtrl.text.trim());
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Documento marcado como Rechazado con motivo documentado.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              child: const Text('Confirmar Rechazo', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
}
