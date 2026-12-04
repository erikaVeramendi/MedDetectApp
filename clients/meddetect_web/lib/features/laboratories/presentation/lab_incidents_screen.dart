import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/lab_order_repository.dart';
import '../domain/lab_order_model.dart';

class LabIncidentsScreen extends StatefulWidget {
  const LabIncidentsScreen({super.key});

  @override
  State<LabIncidentsScreen> createState() => _LabIncidentsScreenState();
}

class _LabIncidentsScreenState extends State<LabIncidentsScreen> {
  String _selectedStatusFilter = 'Todas';

  @override
  Widget build(BuildContext context) {
    final labRepo = context.watch<LabOrderRepository>();
    final incidents = labRepo.incidents.where((i) {
      if (_selectedStatusFilter == 'Todas') return true;
      return i.status == _selectedStatusFilter;
    }).toList();

    return AppScaffold(
      currentRoute: '/lab/incidents',
      title: 'Notificaciones e Incidencias de Laboratorio',
      subtitle: 'Gestión de problemas operativos, muestras no conformes y avisos de calidad analítica',
      actions: [
        ElevatedButton.icon(
          onPressed: () => _showCreateIncidentDialog(context),
          icon: const Icon(Icons.add_alert_rounded, size: 16),
          label: const Text('Nueva Incidencia'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Notice Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 20),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Criterio de Segregación Operativa vs Clínica',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.heading),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Las incidencias de laboratorio gestionan problemas operativos (muestras hemolizadas, datos incompletos, fallos de lectura). Las emergencias clínicas se notifican al médico tratante bajo protocolo hospitalario.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Operational Notifications Section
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
                    'Avisos y Tareas Pendientes del Laboratorio',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.heading),
                  ),
                  const SizedBox(height: 12),
                  _buildNotificationItem(
                    icon: Icons.hourglass_bottom_rounded,
                    color: const Color(0xFFD97706),
                    title: '12 Solicitudes pendientes de procesar',
                    subtitle: 'Existen órdenes que requieren confirmación de recepción y toma de muestra.',
                    actionLabel: 'Ver bandeja',
                    onAction: () => context.go('/lab/requests'),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _buildNotificationItem(
                    icon: Icons.fact_check_rounded,
                    color: const Color(0xFF7C3AED),
                    title: '5 Resultados listos para validación de calidad',
                    subtitle: 'Los parámetros estructurados están cargados y esperando aprobación técnica.',
                    actionLabel: 'Revisar y validar',
                    onAction: () => context.go('/lab/validation'),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _buildNotificationItem(
                    icon: Icons.alarm_on_rounded,
                    color: const Color(0xFF2563EB),
                    title: 'Control de plazos (SLA): Gasometrías de Urgencia',
                    subtitle: 'El tiempo promedio de respuesta está en 28 minutos (dentro del rango estándar < 45m).',
                    actionLabel: 'Seguimiento',
                    onAction: () => context.go('/lab/tracking'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Incidents Filter & List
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Registro de Incidencias Operativas Activas',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.heading),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          _buildStatusChip('Todas'),
                          _buildStatusChip('Abierta'),
                          _buildStatusChip('En revisión'),
                          _buildStatusChip('Resuelta'),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  if (incidents.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'No hay incidencias con el filtro seleccionado.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: incidents.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final inc = incidents[idx];
                        final isResolved = inc.status == 'Resuelta';

                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isResolved ? const Color(0xFFF8FAFC) : const Color(0xFFFEF2F2).withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isResolved ? AppColors.border : const Color(0xFFFCA5A5),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    inc.id,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFFDC2626)),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isResolved ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      inc.status,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: isResolved ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Estudio: ${inc.studyCode}',
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.primary),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${inc.createdAt.hour.toString().padLeft(2, '0')}:${inc.createdAt.minute.toString().padLeft(2, '0')} hrs',
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                inc.title,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.heading),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                inc.description,
                                style: const TextStyle(fontSize: 12.5, color: AppColors.heading),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    'Reportado por: ${inc.createdBy} • Asignado a: ${inc.assignedTo}',
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                  ),
                                  const Spacer(),
                                  if (!isResolved)
                                    ElevatedButton.icon(
                                      onPressed: () => _showResolveDialog(context, inc),
                                      icon: const Icon(Icons.check, size: 14),
                                      label: const Text('Resolver Incidencia'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF16A34A),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                      ),
                                    ),
                                ],
                              ),
                              if (inc.resolutionNotes != null) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Resolución (${inc.resolvedAt}): ${inc.resolutionNotes}',
                                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF166534), fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ],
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
    );
  }

  Widget _buildNotificationItem({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.heading)),
                Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          TextButton(
            onPressed: onAction,
            child: Text(actionLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    final isSelected = _selectedStatusFilter == status;
    return ChoiceChip(
      label: Text(status),
      selected: isSelected,
      onSelected: (val) {
        if (val) setState(() => _selectedStatusFilter = status);
      },
      selectedColor: AppColors.surfaceBlue,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? AppColors.primary : AppColors.textSecondary,
      ),
    );
  }

  void _showCreateIncidentDialog(BuildContext context) {
    final studyCodeCtrl = TextEditingController(text: 'SOL-2026-0812');
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final assignedToCtrl = TextEditingController(text: 'Dra. Camila Valenzuela');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Registrar Nueva Incidencia Operativa', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: studyCodeCtrl,
                  decoration: const InputDecoration(labelText: 'Código del Estudio Asociado *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Título o Resumen de la Incidencia *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Descripción técnica del problema *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: assignedToCtrl,
                  decoration: const InputDecoration(labelText: 'Responsable de Resolver / Escalar *', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () {
                if (titleCtrl.text.isEmpty) return;
                final newInc = LabIncidentItem(
                  id: 'INC-2026-${(context.read<LabOrderRepository>().incidents.length + 1).toString().padLeft(3, '0')}',
                  studyCode: studyCodeCtrl.text.trim(),
                  title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  createdAt: DateTime.now(),
                  createdBy: 'Tec. Manuel González',
                  assignedTo: assignedToCtrl.text.trim(),
                  status: 'Abierta',
                );
                context.read<LabOrderRepository>().addIncident(newInc);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Incidencia operativa registrada.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              child: const Text('Registrar Incidencia', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showResolveDialog(BuildContext context, LabIncidentItem inc) {
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Resolver Incidencia: ${inc.id}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Problema: ${inc.title}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Acción tomada y nota de resolución *',
                    hintText: 'Ej. Se solicitó nueva muestra y se recibió tubo en condiciones óptimas...',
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
                if (notesCtrl.text.isEmpty) return;
                context.read<LabOrderRepository>().resolveIncident(inc.id, notesCtrl.text.trim());
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Incidencia marcada como resuelta.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
              child: const Text('Confirmar Resolución', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
}
