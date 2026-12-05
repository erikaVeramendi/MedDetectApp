import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/lab_order_repository.dart';
import '../domain/lab_order_model.dart';

class LabTrackingScreen extends StatefulWidget {
  const LabTrackingScreen({super.key});

  @override
  State<LabTrackingScreen> createState() => _LabTrackingScreenState();
}

class _LabTrackingScreenState extends State<LabTrackingScreen> {
  String _selectedStage = 'Todos';

  @override
  Widget build(BuildContext context) {
    final labRepo = context.watch<LabOrderRepository>();
    final allOrders = labRepo.orders;

    final filteredOrders = allOrders.where((o) {
      if (_selectedStage == 'Todos') return true;
      if (_selectedStage == 'Recibido') return o.status == LabStudyStatus.recibido;
      if (_selectedStage == 'Aceptado') return o.status == LabStudyStatus.aceptado;
      if (_selectedStage == 'En proceso') return o.status == LabStudyStatus.enProceso;
      if (_selectedStage == 'Por validar') return o.status == LabStudyStatus.pendienteValidacion;
      if (_selectedStage == 'Validado') return o.status == LabStudyStatus.validado;
      if (_selectedStage == 'Entregado') return o.status == LabStudyStatus.entregado;
      if (_selectedStage == 'Excepcionales') {
        return o.status == LabStudyStatus.observado ||
            o.status == LabStudyStatus.rechazado ||
            o.status == LabStudyStatus.cancelado;
      }
      return true;
    }).toList();

    return AppScaffold(
      currentRoute: '/lab/tracking',
      title: 'Seguimiento de Estudios',
      subtitle: 'Trazabilidad en tiempo real del ciclo de vida analítico, alertas de retraso e incidencias',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Visual Stage Pipeline Banner
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Etapas del Ciclo de Vida del Estudio',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.heading),
                  ),
                  const SizedBox(height: 16),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildPipelineStage('Recibido', '${allOrders.where((o) => o.status == LabStudyStatus.recibido).length}', const Color(0xFF475569)),
                        _buildStageArrow(),
                        _buildPipelineStage('Aceptado', '${allOrders.where((o) => o.status == LabStudyStatus.aceptado).length}', const Color(0xFF0284C7)),
                        _buildStageArrow(),
                        _buildPipelineStage('En proceso', '${allOrders.where((o) => o.status == LabStudyStatus.enProceso).length}', const Color(0xFFD97706)),
                        _buildStageArrow(),
                        _buildPipelineStage('Por validar', '${allOrders.where((o) => o.status == LabStudyStatus.pendienteValidacion).length}', const Color(0xFF7C3AED)),
                        _buildStageArrow(),
                        _buildPipelineStage('Validado', '${allOrders.where((o) => o.status == LabStudyStatus.validado).length}', const Color(0xFF16A34A)),
                        _buildStageArrow(),
                        _buildPipelineStage('Entregado', '${allOrders.where((o) => o.status == LabStudyStatus.entregado).length}', const Color(0xFF0D9488)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Filter Tabs & Delay Status
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      _buildStageFilterChip('Todos'),
                      _buildStageFilterChip('Recibido'),
                      _buildStageFilterChip('Aceptado'),
                      _buildStageFilterChip('En proceso'),
                      _buildStageFilterChip('Por validar'),
                      _buildStageFilterChip('Validado'),
                      _buildStageFilterChip('Entregado'),
                      _buildStageFilterChip('Excepcionales'),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.timer_outlined, size: 14, color: Color(0xFFB45309)),
                        SizedBox(width: 6),
                        Text('SLA Urgencias: <= 45 min', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Tracking Cards List
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredOrders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, idx) {
                final order = filteredOrders[idx];
                final isUrgent = order.priority == LabRequestPriority.urgente;

                return Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: order.hasIncident ? const Color(0xFFFCA5A5) : AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: order.status.bgColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: order.status.color.withValues(alpha: 0.4)),
                            ),
                            child: Text(
                              order.status.label,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: order.status.color),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            order.requestCode,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.primary),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              order.studyName,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.heading),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isUrgent)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('PRIORITARIA', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFFDC2626))),
                            ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      Text(
                        'Paciente: ${order.patientName} (${order.patientClinicalId}) • Solicitante: ${order.requestingDoctor} • Procedencia: ${order.source}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),

                      if (order.hasIncident) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.report_problem_rounded, color: Color(0xFFDC2626), size: 16),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Incidencia: ${order.incidentSummary ?? "Alerta operativa"}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFDC2626)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 12),
                      const Divider(color: AppColors.border, height: 1),
                      const SizedBox(height: 10),

                      // Timeline Mini View
                      Row(
                        children: [
                          const Icon(Icons.history_rounded, size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 6),
                          const Text('Cronología de eventos:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.heading)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              order.statusTimeline.isNotEmpty ? order.statusTimeline.last : 'Sin registros de cambio',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: () => _showFullTimeline(context, order),
                            child: const Text('Ver trazabilidad completa', style: TextStyle(fontSize: 11.5)),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPipelineStage(String name, String count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(name, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 4),
          Text(count, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }

  Widget _buildStageArrow() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Icon(Icons.arrow_forward_rounded, size: 16, color: Color(0xFF94A3B8)),
    );
  }

  Widget _buildStageFilterChip(String stage) {
    final isSelected = _selectedStage == stage;
    return ChoiceChip(
      label: Text(stage),
      selected: isSelected,
      onSelected: (val) {
        if (val) setState(() => _selectedStage = stage);
      },
      selectedColor: AppColors.surfaceBlue,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? AppColors.primary : AppColors.textSecondary,
      ),
    );
  }

  void _showFullTimeline(BuildContext context, LabStudyOrder order) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Trazabilidad Completa: ${order.requestCode}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Estudio: ${order.studyName}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Text('Paciente: ${order.patientName} (${order.patientClinicalId})', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  const SizedBox(height: 16),
                  const Text('Historial inmutable de estados y acciones:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  const SizedBox(height: 8),
                  ...order.statusTimeline.asMap().entries.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 10,
                            backgroundColor: AppColors.surfaceBlue,
                            child: Text('${entry.key + 1}', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.primary)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(entry.value, style: const TextStyle(fontSize: 12, color: AppColors.heading))),
                        ],
                      ),
                    );
                  }),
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
