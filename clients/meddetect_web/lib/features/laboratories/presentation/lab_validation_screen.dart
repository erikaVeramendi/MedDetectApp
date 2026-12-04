import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/lab_order_repository.dart';
import '../domain/lab_order_model.dart';

class LabValidationScreen extends StatefulWidget {
  const LabValidationScreen({super.key});

  @override
  State<LabValidationScreen> createState() => _LabValidationScreenState();
}

class _LabValidationScreenState extends State<LabValidationScreen> {
  String? _selectedOrderId;

  @override
  Widget build(BuildContext context) {
    final labRepo = context.watch<LabOrderRepository>();
    final pendingValidationOrders = labRepo.orders
        .where((o) => o.status == LabStudyStatus.pendienteValidacion)
        .toList();

    final activeOrder = pendingValidationOrders.firstWhere(
      (o) => o.id == _selectedOrderId,
      orElse: () => pendingValidationOrders.isNotEmpty ? pendingValidationOrders.first : labRepo.orders.first,
    );

    final checklist = activeOrder.checklist;

    return AppScaffold(
      currentRoute: '/lab/validation',
      title: 'Revisión y Validación de Resultados',
      subtitle: 'Control de calidad, lista de comprobación de integridad y autorización al expediente clínico',
      actions: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFF3E8FF),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFC084FC)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.verified_user_rounded, color: Color(0xFF7C3AED), size: 16),
              const SizedBox(width: 6),
              Text(
                '${pendingValidationOrders.length} Pendientes de Validación',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF7C3AED)),
              ),
            ],
          ),
        ),
      ],
      body: pendingValidationOrders.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.task_alt_rounded, size: 48, color: Color(0xFF16A34A)),
                  SizedBox(height: 12),
                  Text('No hay resultados pendientes de validación.', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.heading)),
                  SizedBox(height: 4),
                  Text('Todos los estudios han sido validados o están en proceso analítico.', style: TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            )
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left: Pending Studies List
                  Expanded(
                    flex: 4,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: const [
                                Icon(Icons.pending_actions_rounded, color: Color(0xFF7C3AED), size: 18),
                                SizedBox(width: 8),
                                Text(
                                  'Estudios por Validar',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.heading),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1, color: AppColors.border),
                          Expanded(
                            child: ListView.separated(
                              itemCount: pendingValidationOrders.length,
                              separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.border),
                              itemBuilder: (context, index) {
                                final order = pendingValidationOrders[index];
                                final isSelected = order.id == activeOrder.id;

                                return ListTile(
                                  selected: isSelected,
                                  selectedTileColor: const Color(0xFFF5F3FF),
                                  title: Row(
                                    children: [
                                      Text(
                                        order.requestCode,
                                        style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF7C3AED), fontSize: 12.5),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          order.studyName,
                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.heading),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${order.patientName} (${order.patientClinicalId})', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                                        Text('Registrado por: ${order.registeredBy ?? "Técnico"} • ${order.parameters.length} parámetros', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                      ],
                                    ),
                                  ),
                                  trailing: CircleAvatar(
                                    radius: 12,
                                    backgroundColor: order.checklist.isAllPassed ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                    child: Text(
                                      '${order.checklist.completedCount}/7',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: order.checklist.isAllPassed ? const Color(0xFF16A34A) : const Color(0xFFD97706),
                                      ),
                                    ),
                                  ),
                                  onTap: () {
                                    setState(() {
                                      _selectedOrderId = order.id;
                                    });
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Right: Detail, 7-Point Checklist, and Authorization Actions
                  Expanded(
                    flex: 7,
                    child: SingleChildScrollView(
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
                            // Header of Active Order
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${activeOrder.requestCode} — ${activeOrder.studyName}',
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.heading),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Paciente: ${activeOrder.patientName} (ID Clínico: ${activeOrder.patientClinicalId})',
                                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3E8FF),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Pendiente de Validación',
                                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF7C3AED)),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),
                            const Divider(color: AppColors.border),
                            const SizedBox(height: 12),

                            // Parameters Table Preview
                            const Text(
                              'Valores Transcritos a Validar:',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.heading),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                children: activeOrder.parameters.map((p) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    child: Row(
                                      children: [
                                        Expanded(flex: 3, child: Text(p.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                                        Expanded(
                                          flex: 2,
                                          child: Text(
                                            '${p.value} ${p.unit}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: p.isOutOfRange ? const Color(0xFFDC2626) : AppColors.heading,
                                            ),
                                          ),
                                        ),
                                        Expanded(flex: 2, child: Text('Ref: ${p.referenceRange}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary))),
                                        Expanded(flex: 3, child: Text(p.observation, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary))),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),

                            const SizedBox(height: 20),

                            // 7-Point Quality Checklist Card
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFAF5FF),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE9D5FF)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'Lista de Comprobación de Calidad e Integridad (7 Requisitos)',
                                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF6B21A8)),
                                      ),
                                      Text(
                                        '${checklist.completedCount}/7 Completados',
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF6B21A8)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  _buildCheckItem(
                                    '1. El paciente y el estudio están correctamente asociados con identificador único.',
                                    checklist.isPatientMatchVerified,
                                    (v) => labRepo.updateChecklist(activeOrder.id, checklist.copyWith(isPatientMatchVerified: v)),
                                  ),
                                  _buildCheckItem(
                                    '2. Los parámetros obligatorios del tipo de estudio están completos.',
                                    checklist.isRequiredParamsComplete,
                                    (v) => labRepo.updateChecklist(activeOrder.id, checklist.copyWith(isRequiredParamsComplete: v)),
                                  ),
                                  _buildCheckItem(
                                    '3. Los valores y las unidades de medida están registrados correctamente.',
                                    checklist.areValuesAndUnitsCoherent,
                                    (v) => labRepo.updateChecklist(activeOrder.id, checklist.copyWith(areValuesAndUnitsCoherent: v)),
                                  ),
                                  _buildCheckItem(
                                    '4. Los rangos de referencia corresponden a la prueba y técnica analítica.',
                                    checklist.isRefRangeAccurate,
                                    (v) => labRepo.updateChecklist(activeOrder.id, checklist.copyWith(isRefRangeAccurate: v)),
                                  ),
                                  _buildCheckItem(
                                    '5. El informe adjunto o trazabilidad documental corresponde al estudio.',
                                    checklist.isAttachedDocMatched,
                                    (v) => labRepo.updateChecklist(activeOrder.id, checklist.copyWith(isAttachedDocMatched: v)),
                                  ),
                                  _buildCheckItem(
                                    '6. No existen errores de formato ni datos contradictorios sin resolver.',
                                    checklist.isFormatValid,
                                    (v) => labRepo.updateChecklist(activeOrder.id, checklist.copyWith(isFormatValid: v)),
                                  ),
                                  _buildCheckItem(
                                    '7. Las observaciones técnicas necesarias quedaron debidamente registradas.',
                                    checklist.areTechnicalNotesIncluded,
                                    (v) => labRepo.updateChecklist(activeOrder.id, checklist.copyWith(areTechnicalNotesIncluded: v)),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Post-validation information banner
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFBFDBFE)),
                              ),
                              child: Row(
                                children: const [
                                  Icon(Icons.info_outline, color: Color(0xFF2563EB), size: 18),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Al validar: El resultado pasa a estado "Validado", queda disponible en el expediente clínico del médico y se registra firma de auditoría inmutable.',
                                      style: TextStyle(fontSize: 11.5, color: Color(0xFF1E40AF)),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Action Buttons
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _showReturnDialog(context, activeOrder),
                                  icon: const Icon(Icons.replay_rounded, size: 16, color: Color(0xFFEA580C)),
                                  label: const Text('Devolver para Corrección', style: TextStyle(color: Color(0xFFEA580C))),
                                  style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFEA580C))),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _showUnprocessableDialog(context, activeOrder),
                                  icon: const Icon(Icons.block_rounded, size: 16, color: Color(0xFFDC2626)),
                                  label: const Text('Marcar No Procesable', style: TextStyle(color: Color(0xFFDC2626))),
                                  style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFDC2626))),
                                ),
                                const Spacer(),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    labRepo.validateAndPublish(activeOrder.id, 'Tec. Manuel González (Validación Autorizada)');
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Estudio ${activeOrder.requestCode} validado y publicado al expediente clínico del paciente.'),
                                        backgroundColor: const Color(0xFF16A34A),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.check_circle_rounded, size: 18),
                                  label: const Text('Validar y Publicar en Expediente'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF16A34A),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildCheckItem(String text, bool isChecked, ValueChanged<bool> onChanged) {
    return InkWell(
      onTap: () => onChanged(!isChecked),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Checkbox(
              value: isChecked,
              activeColor: const Color(0xFF7C3AED),
              onChanged: (v) => onChanged(v ?? false),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isChecked ? FontWeight.w600 : FontWeight.w400,
                  color: isChecked ? const Color(0xFF4C1D95) : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showReturnDialog(BuildContext context, LabStudyOrder order) {
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Devolver para Corrección: ${order.requestCode}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Indique qué campos o valores deben corregirse y el motivo técnico de la devolución:',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Motivo de devolución *', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () {
                if (reasonCtrl.text.isEmpty) return;
                context.read<LabOrderRepository>().returnForCorrection(order.id, reasonCtrl.text.trim());
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Estudio devuelto al responsable para corrección con nota técnica.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEA580C)),
              child: const Text('Devolver Estudio', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showUnprocessableDialog(BuildContext context, LabStudyOrder order) {
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Marcar No Procesable: ${order.requestCode}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Registre la causal técnica o física por la cual este estudio no puede procesarse (muestra insuficiente, coagulada, tubo erróneo).',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Causal técnica *', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () {
                if (reasonCtrl.text.isEmpty) return;
                context.read<LabOrderRepository>().returnForCorrection(order.id, 'NO PROCESABLE: ${reasonCtrl.text.trim()}');
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Estudio marcado como No Procesable con registro en bitácora.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              child: const Text('Confirmar No Procesable', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
}
