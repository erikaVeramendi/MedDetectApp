import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/lab_order_repository.dart';
import '../domain/lab_order_model.dart';

class LabDashboardScreen extends StatefulWidget {
  const LabDashboardScreen({super.key});

  @override
  State<LabDashboardScreen> createState() => _LabDashboardScreenState();
}

class _LabDashboardScreenState extends State<LabDashboardScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchFilter = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labRepo = context.watch<LabOrderRepository>();
    final pendingCount = labRepo.pendingRequestsCount;
    final inProcessCount = labRepo.inProcessCount;
    final toValidateCount = labRepo.pendingValidationCount;
    final incidentsCount = labRepo.activeIncidentsCount;

    final allOrders = labRepo.orders;
    final filteredOrders = allOrders.where((o) {
      if (_searchFilter.isEmpty) return true;
      final q = _searchFilter.toLowerCase();
      return o.requestCode.toLowerCase().contains(q) ||
          o.patientName.toLowerCase().contains(q) ||
          o.patientClinicalId.toLowerCase().contains(q) ||
          o.studyName.toLowerCase().contains(q);
    }).take(8).toList();

    final now = DateTime.now();
    final updateTimeStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return AppScaffold(
      currentRoute: '/lab/dashboard',
      title: 'Panel de Control de Laboratorio',
      subtitle: 'Resumen operativo, solicitudes pendientes y flujo analítico',
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
          tooltip: 'Actualizar indicadores',
          onPressed: () {
            setState(() {});
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Indicadores de laboratorio sincronizados con base de datos'),
                duration: Duration(seconds: 2),
              ),
            );
          },
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Bar with System Status & Timestamp
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceBlue,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.biotech_rounded, color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Unidad de Diagnóstico Respiratorio y Bioquímica Clínica',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.heading,
                          ),
                        ),
                        Text(
                          'Módulo activo con recepción manual autorizada e integración de expediente',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.schedule_rounded, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Text(
                          'Última actualización: $updateTimeStr',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // 4 Real KPI Cards
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;
                return GridView.count(
                  crossAxisCount: isWide ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: isWide ? 1.35 : 1.15,
                  children: [
                    _buildKpiCard(
                      title: 'Solicitudes pendientes',
                      value: pendingCount.toString(),
                      subtitle: 'Recibidas y por aceptar',
                      icon: Icons.inbox_rounded,
                      color: const Color(0xFF2563EB),
                      bgColor: const Color(0xFFEFF6FF),
                      onTap: () => context.go('/lab/requests'),
                    ),
                    _buildKpiCard(
                      title: 'Estudios en proceso',
                      value: inProcessCount.toString(),
                      subtitle: 'Fase analítica y mediciones',
                      icon: Icons.hourglass_top_rounded,
                      color: const Color(0xFFD97706),
                      bgColor: const Color(0xFFFFFBEB),
                      onTap: () => context.go('/lab/tracking'),
                    ),
                    _buildKpiCard(
                      title: 'Por validar',
                      value: toValidateCount.toString(),
                      subtitle: 'Revisión técnica de calidad',
                      icon: Icons.fact_check_rounded,
                      color: const Color(0xFF7C3AED),
                      bgColor: const Color(0xFFF5F3FF),
                      onTap: () => context.go('/lab/validation'),
                    ),
                    _buildKpiCard(
                      title: 'Con incidencias',
                      value: incidentsCount.toString(),
                      subtitle: 'Muestras u órdenes con alerta',
                      icon: Icons.warning_amber_rounded,
                      color: const Color(0xFFDC2626),
                      bgColor: const Color(0xFFFEF2F2),
                      onTap: () => context.go('/lab/incidents'),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 24),

            // Quick Actions Bar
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
                    'Acciones Rápidas de Laboratorio',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.heading,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _buildQuickActionButton(
                        context,
                        label: 'Abrir solicitudes pendientes',
                        icon: Icons.inbox_rounded,
                        color: const Color(0xFF2563EB),
                        onTap: () => context.go('/lab/requests'),
                      ),
                      _buildQuickActionButton(
                        context,
                        label: 'Registrar resultados',
                        icon: Icons.edit_note_rounded,
                        color: const Color(0xFF0D9488),
                        onTap: () => context.go('/lab/results'),
                      ),
                      _buildQuickActionButton(
                        context,
                        label: 'Cargar un informe PDF',
                        icon: Icons.upload_file_rounded,
                        color: const Color(0xFF0284C7),
                        onTap: () => context.go('/lab/documents'),
                      ),
                      _buildQuickActionButton(
                        context,
                        label: 'Revisar antes de publicar',
                        icon: Icons.verified_user_rounded,
                        color: const Color(0xFF7C3AED),
                        onTap: () => context.go('/lab/validation'),
                      ),
                      _buildQuickActionButton(
                        context,
                        label: 'Consultar incidencias',
                        icon: Icons.report_problem_outlined,
                        color: const Color(0xFFDC2626),
                        onTap: () => context.go('/lab/incidents'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Search Bar & Filter
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: AppColors.textSecondary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Buscar estudio por código (ej. SOL-2026-0812), paciente o ID clínico...',
                        border: InputBorder.none,
                        isDense: true,
                        hintStyle: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
                      ),
                      onChanged: (val) {
                        setState(() {
                          _searchFilter = val;
                        });
                      },
                    ),
                  ),
                  if (_searchFilter.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, size: 18, color: AppColors.textSecondary),
                      onPressed: () {
                        setState(() {
                          _searchCtrl.clear();
                          _searchFilter = '';
                        });
                      },
                    ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Recent Studies Table
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Últimas Solicitudes y Estudios en Gestión',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.heading,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => context.go('/lab/requests'),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                          label: const Text('Ver todas las solicitudes'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  if (filteredOrders.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          'No se encontraron estudios con el criterio de búsqueda.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filteredOrders.length,
                      separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.border),
                      itemBuilder: (context, index) {
                        final order = filteredOrders[index];
                        return Material(
                          color: Colors.transparent,
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                            leading: CircleAvatar(
                              radius: 18,
                              backgroundColor: order.status.bgColor,
                              child: Icon(
                                _getCategoryIcon(order.testCategory),
                                color: order.status.color,
                                size: 18,
                              ),
                            ),
                            title: Row(
                              children: [
                                Text(
                                  order.requestCode,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    order.studyName,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.heading,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (order.priority == LabRequestPriority.urgente) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEE2E2),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'URGENTE',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFDC2626),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${order.patientName} (${order.patientClinicalId})',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text('•', style: TextStyle(color: AppColors.textSecondary)),
                                  const SizedBox(width: 8),
                                  Text(
                                    order.source,
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: order.status.bgColor,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: order.status.color.withValues(alpha: 0.3)),
                                  ),
                                  child: Text(
                                    order.status.label,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: order.status.color,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                              ],
                            ),
                            onTap: () {
                              if (order.status == LabStudyStatus.pendienteValidacion) {
                                context.go('/lab/validation');
                              } else if (order.status == LabStudyStatus.enProceso) {
                                context.go('/lab/results');
                              } else {
                                context.go('/lab/requests');
                              }
                            },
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

  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 16),
                ),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: color,
                letterSpacing: -1,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: color),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.heading,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.heading,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        elevation: 0,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Gasometría':
        return Icons.air_rounded;
      case 'Hematología':
        return Icons.bloodtype_rounded;
      case 'Inmunología':
        return Icons.shield_rounded;
      case 'Microbiología':
        return Icons.coronavirus_rounded;
      case 'Citología':
        return Icons.science_rounded;
      default:
        return Icons.biotech_rounded;
    }
  }
}
