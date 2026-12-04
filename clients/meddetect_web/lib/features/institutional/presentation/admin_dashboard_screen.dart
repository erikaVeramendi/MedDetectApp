import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/metric_card.dart';
import '../../auth/presentation/auth_provider.dart';
import '../data/admin_repository.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final adminRepo = context.watch<AdminRepository>();
    final adminName = user?.fullName ?? 'Dr. Roberto Mendoza';

    final totalUsers = adminRepo.users.length;
    final activeUsers = adminRepo.totalActiveUsers;
    final suspendedUsers = adminRepo.totalSuspendedUsers;
    final pendingUsers = adminRepo.totalPendingUsers;

    final healthyServices = adminRepo.healthyServicesCount;
    final totalServices = adminRepo.services.length;

    final totalAiTasks = adminRepo.totalAiTasksCount;
    final failedAiTasks = adminRepo.failedAiTasksCount;

    final openIncidents = adminRepo.activeIncidentsCount;

    return AppScaffold(
      currentRoute: '/admin',
      title: 'Panel de Control Institucional',
      subtitle: 'Supervisión técnica de la plataforma, gobernanza de cuentas y componentes de IA',
      actions: [
        ElevatedButton.icon(
          onPressed: () => context.go('/admin/incidents'),
          icon: const Icon(Icons.warning_amber_rounded, size: 16),
          label: const Text('Incidencias Técnicas'),
          style: ElevatedButton.styleFrom(
            backgroundColor: openIncidents > 0 ? const Color(0xFFDC2626) : AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // Banner Directivo Institucional
          Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF1E293B), // Slate deep
                  Color(0xFF2E4057), // Heading Slate
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.aqua.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.aqua, width: 0.8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.shield_rounded, color: AppColors.aqua, size: 13),
                            SizedBox(width: 6),
                            Text(
                              'Consola de Administración y Gobierno Técnico',
                              style: TextStyle(
                                color: AppColors.aqua,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Bienvenido, $adminName',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Supervisión de salud de microservicios, seguridad criptográfica, trazabilidad inmutable y gestión de usuarios autorizados.',
                        style: TextStyle(
                          color: Color(0xFFD4E7F5),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                  ),
                  child: Column(
                    children: [
                      const Text('Servicios Activos', style: TextStyle(color: AppColors.pastelBlue, fontSize: 11)),
                      const SizedBox(height: 4),
                      Text(
                        '$healthyServices / $totalServices',
                        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                      ),
                      const Text('Infraestructura 100% OK', style: TextStyle(color: AppColors.aqua, fontSize: 10, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Macro KPI Cards (Usuarios, Servicios, Procesamiento, Incidencias)
          Row(
            children: [
              Expanded(
                child: MetricCard(
                  title: 'Usuarios en Plataforma',
                  value: '$totalUsers',
                  subtitle: '$activeUsers activos • $suspendedUsers susp. • $pendingUsers pend.',
                  icon: Icons.people_alt_rounded,
                  iconColor: AppColors.primary,
                  iconBgColor: AppColors.surfaceBlue,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: MetricCard(
                  title: 'Componentes Técnicos',
                  value: '$healthyServices / $totalServices',
                  subtitle: 'PostgreSQL, :8000, :8001, :8002',
                  icon: Icons.dns_rounded,
                  iconColor: const Color(0xFF16A34A),
                  iconBgColor: const Color(0xFFDCFCE7),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: MetricCard(
                  title: 'Procesamiento de IA',
                  value: '$totalAiTasks',
                  subtitle: '$failedAiTasks tareas con error en 24h',
                  icon: Icons.psychology_rounded,
                  iconColor: AppColors.secondary,
                  iconBgColor: AppColors.skyBlue,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: MetricCard(
                  title: 'Incidencias Técnicas',
                  value: '$openIncidents',
                  subtitle: openIncidents == 0 ? 'Sin incidentes críticos' : 'Requieren atención técnica',
                  icon: Icons.warning_amber_rounded,
                  iconColor: openIncidents > 0 ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                  iconBgColor: openIncidents > 0 ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Accesos Rápidos
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.bolt_rounded, color: AppColors.primary, size: 20),
                      SizedBox(width: 8),
                      Text('Accesos Rápidos de Administración', style: AppTypography.heading3),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _buildQuickActionBtn(
                        context,
                        icon: Icons.person_add_alt_1_rounded,
                        label: 'Gestionar Usuarios',
                        route: '/admin/users',
                        color: AppColors.primary,
                      ),
                      _buildQuickActionBtn(
                        context,
                        icon: Icons.security_rounded,
                        label: 'Matriz de Permisos',
                        route: '/admin/roles',
                        color: const Color(0xFF4338CA),
                      ),
                      _buildQuickActionBtn(
                        context,
                        icon: Icons.business_rounded,
                        label: 'Instituciones y Centros',
                        route: '/admin/institutions',
                        color: const Color(0xFF0D9488),
                      ),
                      _buildQuickActionBtn(
                        context,
                        icon: Icons.cloud_sync_rounded,
                        label: 'Bóveda y Respaldos',
                        route: '/admin/storage',
                        color: const Color(0xFF2563EB),
                      ),
                      _buildQuickActionBtn(
                        context,
                        icon: Icons.psychology_rounded,
                        label: 'Supervisión de Modelos IA',
                        route: '/admin/ai-models',
                        color: const Color(0xFF7C3AED),
                      ),
                      _buildQuickActionBtn(
                        context,
                        icon: Icons.dns_rounded,
                        label: 'Supervisión Técnica',
                        route: '/admin/system-health',
                        color: const Color(0xFF059669),
                      ),
                      _buildQuickActionBtn(
                        context,
                        icon: Icons.policy_rounded,
                        label: 'Bitácora de Auditoría',
                        route: '/admin/audit',
                        color: const Color(0xFFB45309),
                      ),
                      _buildQuickActionBtn(
                        context,
                        icon: Icons.tune_rounded,
                        label: 'Configuración General',
                        route: '/admin/settings',
                        color: const Color(0xFF475569),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // 2 Columns: Services Health Overview + Recent Audit & Security Events
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Col Izquierda: Estado de Servicios
              Expanded(
                flex: 3,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: const [
                                Icon(Icons.dns_rounded, color: AppColors.primary, size: 20),
                                SizedBox(width: 8),
                                Text('Estado de Componentes de la Plataforma', style: AppTypography.heading3),
                              ],
                            ),
                            TextButton.icon(
                              onPressed: () => context.go('/admin/system-health'),
                              icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                              label: const Text('Ver todos'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Monitoreo en tiempo real de endpoints, bases de datos y microservicios. Datos provienen de sondas activas.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 12),

                        ...adminRepo.services.take(5).map((srv) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 4,
                                  backgroundColor: srv.statusColor,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        srv.name,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.heading),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        srv.details,
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: srv.statusBgColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    srv.status,
                                    style: TextStyle(
                                      color: srv.statusColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceBlue,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${srv.latencyMs} ms',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontFamily: 'monospace',
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 24),

              // Col Derecha: Actividad Reciente de Auditoría y Avisos de Seguridad
              Expanded(
                flex: 2,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: const [
                                Icon(Icons.history_rounded, color: AppColors.primary, size: 20),
                                SizedBox(width: 8),
                                Text('Auditoría Reciente', style: AppTypography.heading3),
                              ],
                            ),
                            TextButton(
                              onPressed: () => context.go('/admin/audit'),
                              child: const Text('Ver bitácora'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Registro inmutable de accesos y operaciones administrativas.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 12),

                        ...adminRepo.auditLogs.take(4).map((log) {
                          final isWarn = log.status == 'WARNING' || log.status == 'SECURITY_ALERT';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: isWarn ? const Color(0xFFFEE2E2) : AppColors.surfaceBlue,
                                  child: Icon(
                                    isWarn ? Icons.shield_outlined : Icons.check_circle_outline,
                                    size: 15,
                                    color: isWarn ? const Color(0xFFDC2626) : AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        log.action,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, fontFamily: 'monospace'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        log.resource,
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        'Por: ${log.userEmail}',
                                        style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionBtn(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String route,
    required Color color,
  }) {
    return InkWell(
      onTap: () => context.go(route),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
