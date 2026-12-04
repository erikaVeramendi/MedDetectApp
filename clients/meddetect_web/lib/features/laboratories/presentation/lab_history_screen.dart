import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/lab_order_repository.dart';
import '../domain/lab_order_model.dart';

class LabHistoryScreen extends StatefulWidget {
  const LabHistoryScreen({super.key});

  @override
  State<LabHistoryScreen> createState() => _LabHistoryScreenState();
}

class _LabHistoryScreenState extends State<LabHistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _categoryFilter = 'Todas';
  bool _onlyCorrected = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labRepo = context.watch<LabOrderRepository>();
    final allOrders = labRepo.orders;

    final historyList = allOrders.where((o) {
      if (_onlyCorrected && o.versions.isEmpty) return false;
      if (_categoryFilter != 'Todas' && o.testCategory != _categoryFilter) return false;

      final q = _searchCtrl.text.trim().toLowerCase();
      if (q.isNotEmpty) {
        final match = o.requestCode.toLowerCase().contains(q) ||
            o.patientName.toLowerCase().contains(q) ||
            o.patientClinicalId.toLowerCase().contains(q) ||
            o.studyName.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();

    return AppScaffold(
      currentRoute: '/lab/history',
      title: 'Historial y Búsqueda de Laboratorio',
      subtitle: 'Consulta de estudios históricos, trazabilidad de correcciones versionadas y comparativa técnica',
      actions: [
        OutlinedButton.icon(
          onPressed: () => _showParameterTrendComparison(context, allOrders),
          icon: const Icon(Icons.show_chart_rounded, size: 16),
          label: const Text('Comparar Tendencias'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
      ],
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Filter and Search Toolbar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Buscar por código, paciente, RUN o examen...',
                        prefixIcon: Icon(Icons.search_rounded, size: 20, color: AppColors.textSecondary),
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 14),
                  DropdownButton<String>(
                    value: _categoryFilter,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'Todas', child: Text('Todas las categorías')),
                      DropdownMenuItem(value: 'Gasometría', child: Text('Gasometría')),
                      DropdownMenuItem(value: 'Hematología', child: Text('Hematología')),
                      DropdownMenuItem(value: 'Inmunología', child: Text('Inmunología')),
                      DropdownMenuItem(value: 'Bioquímica', child: Text('Bioquímica')),
                      DropdownMenuItem(value: 'Microbiología', child: Text('Microbiología')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _categoryFilter = v);
                    },
                  ),
                  const SizedBox(width: 14),
                  FilterChip(
                    label: const Text('Solo corregidos / rectificados'),
                    selected: _onlyCorrected,
                    onSelected: (val) => setState(() => _onlyCorrected = val),
                    selectedColor: AppColors.surfaceBlue,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: _onlyCorrected ? FontWeight.w700 : FontWeight.w500,
                      color: _onlyCorrected ? AppColors.primary : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // History Records Table
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: historyList.isEmpty
                    ? const Center(
                        child: Text(
                          'No se encontraron estudios que coincidan con la búsqueda histórica.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ListView.separated(
                          itemCount: historyList.length,
                          separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.border),
                          itemBuilder: (context, idx) {
                            final order = historyList[idx];
                            final hasVersions = order.versions.isNotEmpty;

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                              leading: CircleAvatar(
                                radius: 20,
                                backgroundColor: order.status.bgColor,
                                child: Icon(
                                  hasVersions ? Icons.published_with_changes_rounded : Icons.science_outlined,
                                  color: order.status.color,
                                  size: 20,
                                ),
                              ),
                              title: Row(
                                children: [
                                  Text(
                                    order.requestCode,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primary),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      order.studyName,
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.heading),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (hasVersions) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: const Color(0xFFF59E0B)),
                                      ),
                                      child: Text(
                                        'Versión #${order.versions.length + 1} (Corregido)',
                                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFFB45309)),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: order.status.bgColor,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      order.status.label,
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: order.status.color),
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Paciente: ${order.patientName} (${order.patientClinicalId}) • Validador: ${order.validatedBy ?? "Pendiente"} • Fecha: ${order.requestDate.day}/${order.requestDate.month}/${order.requestDate.year}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (order.status == LabStudyStatus.validado)
                                    IconButton(
                                      icon: const Icon(Icons.edit_note_rounded, color: Color(0xFFD97706), size: 20),
                                      tooltip: 'Registrar Corrección Versionada',
                                      onPressed: () => _showRectifyDialog(context, order),
                                    ),
                                  IconButton(
                                    icon: const Icon(Icons.visibility_outlined, color: AppColors.primary, size: 20),
                                    tooltip: 'Ver Ficha Histórica',
                                    onPressed: () => _showHistoryDetailDialog(context, order),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showHistoryDetailDialog(BuildContext context, LabStudyOrder order) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              const Icon(Icons.history_edu_rounded, color: AppColors.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ficha Histórica: ${order.requestCode}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(order.studyName, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 580,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Paciente: ${order.patientName} (ID: ${order.patientClinicalId})', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Text('Médico Solicitante: ${order.requestingDoctor}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  Text('Validador Oficial: ${order.validatedBy ?? "Sin validación final"}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  const SizedBox(height: 14),
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 10),
                  const Text('Resultados y Parámetros Registrados:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: order.parameters.map((p) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          child: Row(
                            children: [
                              Expanded(flex: 3, child: Text(p.name, style: const TextStyle(fontSize: 12))),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  '${p.value} ${p.unit}',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.isOutOfRange ? const Color(0xFFDC2626) : AppColors.heading),
                                ),
                              ),
                              Expanded(flex: 2, child: Text(p.referenceRange, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary))),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  if (order.versions.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Historial Inmutable de Correcciones Versionadas:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFFB45309))),
                    const SizedBox(height: 8),
                    ...order.versions.map((v) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Versión #${v.versionNumber}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFFB45309))),
                                Text('${v.modifiedAt}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('Motivo de rectificación: ${v.reason}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            Text('Modificado por: ${v.modifiedBy}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
          ],
        );
      },
    );
  }

  void _showRectifyDialog(BuildContext context, LabStudyOrder order) {
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Rectificar Resultado Publicado: ${order.requestCode}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'El sistema no sobrescribirá silenciosamente el resultado. Creará una nueva versión auditada con motivo registrado y trazabilidad pública para el médico tratante.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Motivo y justificación de la corrección *',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () {
                if (reasonCtrl.text.isEmpty) return;
                context.read<LabOrderRepository>().rectifyPublishedResult(
                      order.id,
                      reasonCtrl.text.trim(),
                      order.parameters,
                      'Tec. Manuel González',
                    );
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Corrección versionada registrada con éxito y agregada a la auditoría.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
              child: const Text('Guardar Rectificación Versionada', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showParameterTrendComparison(BuildContext context, List<LabStudyOrder> orders) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Comparación Técnica de Tendencias en Parámetros', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: const Text(
                      'Advertencia metodológica: La comparación de tendencias solo es técnicamente válida si las pruebas comparten el mismo método analítico, unidades y rangos de referencia. No emita diagnósticos clínicos automáticos.',
                      style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Evolución de Gasometría Arterial — Paciente Carlos Morales (HC-2024-0012)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 10),
                  Table(
                    border: TableBorder.all(color: AppColors.border),
                    children: const [
                      TableRow(
                        decoration: BoxDecoration(color: Color(0xFFF1F5F9)),
                        children: [
                          Padding(padding: EdgeInsets.all(8), child: Text('Parámetro', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                          Padding(padding: EdgeInsets.all(8), child: Text('Hace 3 días', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                          Padding(padding: EdgeInsets.all(8), child: Text('Hoy (Control)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                          Padding(padding: EdgeInsets.all(8), child: Text('Delta / Tendencia', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        ],
                      ),
                      TableRow(
                        children: [
                          Padding(padding: EdgeInsets.all(8), child: Text('pH', style: TextStyle(fontSize: 12))),
                          Padding(padding: EdgeInsets.all(8), child: Text('7.32', style: TextStyle(fontSize: 12))),
                          Padding(padding: EdgeInsets.all(8), child: Text('7.36', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF16A34A)))),
                          Padding(padding: EdgeInsets.all(8), child: Text('+0.04 (Mejoría)', style: TextStyle(fontSize: 12, color: Color(0xFF16A34A)))),
                        ],
                      ),
                      TableRow(
                        children: [
                          Padding(padding: EdgeInsets.all(8), child: Text('PaO2 (mmHg)', style: TextStyle(fontSize: 12))),
                          Padding(padding: EdgeInsets.all(8), child: Text('58.0', style: TextStyle(fontSize: 12))),
                          Padding(padding: EdgeInsets.all(8), child: Text('64.5', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF16A34A)))),
                          Padding(padding: EdgeInsets.all(8), child: Text('+6.5 mmHg', style: TextStyle(fontSize: 12, color: Color(0xFF16A34A)))),
                        ],
                      ),
                      TableRow(
                        children: [
                          Padding(padding: EdgeInsets.all(8), child: Text('PaCO2 (mmHg)', style: TextStyle(fontSize: 12))),
                          Padding(padding: EdgeInsets.all(8), child: Text('56.0', style: TextStyle(fontSize: 12))),
                          Padding(padding: EdgeInsets.all(8), child: Text('52.1', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF16A34A)))),
                          Padding(padding: EdgeInsets.all(8), child: Text('-3.9 mmHg', style: TextStyle(fontSize: 12, color: Color(0xFF16A34A)))),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
          ],
        );
      },
    );
  }
}
