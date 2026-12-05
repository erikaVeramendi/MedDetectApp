import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../features/auth/presentation/auth_provider.dart';
import '../../features/laboratories/data/lab_order_repository.dart';
import 'meddetect_brand_logo.dart';

class SidebarNavigation extends StatelessWidget {
  final String currentRoute;
  final bool isDrawer;

  const SidebarNavigation({
    super.key,
    required this.currentRoute,
    this.isDrawer = false,
  });

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final labRepo = context.watch<LabOrderRepository>();
    final user = authProvider.currentUser;
    final isAdmin = user?.isAdmin ?? false;
    final isLaboratory = user?.isLaboratory ?? false;
    final pendingReq = labRepo.pendingRequestsCount;
    final pendingVal = labRepo.pendingValidationCount;
    final activeInc = labRepo.activeIncidentsCount;

    return Container(
      width: 268,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border(
          right: BorderSide(color: Color(0xFF334155), width: 1),
        ),
      ),
      child: Column(
        children: [
          // Brand Header con el Logo Oficial de MedDetect
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Row(
              children: [
                const MedDetectBrandLogo.icon(size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: const TextSpan(
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                      children: [
                        TextSpan(
                          text: 'Med',
                          style: TextStyle(color: Color(0xFF24CFCF)),
                        ),
                        TextSpan(
                          text: 'Detect',
                          style: TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(color: Color(0xFF334155), height: 1),

          // Main Navigation Links depending on user role
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
              children: [
                if (isLaboratory) ...[
                  _buildSectionHeader('LABORATORIO'),
                  _buildNavItem(
                    context,
                    title: 'Panel de Control',
                    icon: Icons.grid_view_rounded,
                    route: '/lab/dashboard',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Solicitudes de Estudios',
                    icon: Icons.inbox_rounded,
                    route: '/lab/requests',
                    badge: pendingReq > 0 ? '$pendingReq' : null,
                  ),
                  _buildNavItem(
                    context,
                    title: 'Registro de Resultados',
                    icon: Icons.edit_note_rounded,
                    route: '/lab/results',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Documentos e Informes',
                    icon: Icons.folder_shared_rounded,
                    route: '/lab/documents',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Revisión y Validación',
                    icon: Icons.fact_check_rounded,
                    route: '/lab/validation',
                    badge: pendingVal > 0 ? '$pendingVal' : null,
                  ),
                  _buildNavItem(
                    context,
                    title: 'Seguimiento de Estudios',
                    icon: Icons.alt_route_rounded,
                    route: '/lab/tracking',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Historial y Búsqueda',
                    icon: Icons.manage_search_rounded,
                    route: '/lab/history',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Incidencias',
                    icon: Icons.warning_amber_rounded,
                    route: '/lab/incidents',
                    badge: activeInc > 0 ? '$activeInc' : null,
                  ),
                  _buildNavItem(
                    context,
                    title: 'Configuración',
                    icon: Icons.settings_rounded,
                    route: '/lab/settings',
                  ),
                ] else if (!isAdmin) ...[
                  _buildSectionHeader('MENÚ CLÍNICO'),
                  _buildNavItem(
                    context,
                    title: 'Panel Principal',
                    icon: Icons.grid_view_rounded,
                    route: '/dashboard',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Pacientes',
                    icon: Icons.people_alt_rounded,
                    route: '/patients',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Agenda Médica',
                    icon: Icons.calendar_month_rounded,
                    route: '/doctor/agenda',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Dictado Clínico en Vivo',
                    icon: Icons.graphic_eq_rounded,
                    route: '/consultation/live',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Consultas Médicas',
                    icon: Icons.medical_services_rounded,
                    route: '/consultations',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Seguimiento Longitudinal',
                    icon: Icons.compare_rounded,
                    route: '/tracking',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Laboratorios y Estudios',
                    icon: Icons.biotech_rounded,
                    route: '/laboratories',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Radiografías e IA',
                    icon: Icons.auto_awesome_rounded,
                    route: '/ai-analysis',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Informes y Alertas',
                    icon: Icons.notifications_active_rounded,
                    route: '/alerts-reports',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Configuración',
                    icon: Icons.settings_rounded,
                    route: '/settings',
                  ),
                ] else ...[
                  _buildSectionHeader('ADMINISTRACIÓN'),
                  _buildNavItem(
                    context,
                    title: 'Panel de Control',
                    icon: Icons.grid_view_rounded,
                    route: '/admin',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Gestión de Usuarios',
                    icon: Icons.manage_accounts_rounded,
                    route: '/admin/users',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Roles y Permisos',
                    icon: Icons.security_rounded,
                    route: '/admin/roles',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Instituciones y Centros',
                    icon: Icons.business_rounded,
                    route: '/admin/institutions',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Datos y Almacenamiento',
                    icon: Icons.cloud_sync_rounded,
                    route: '/admin/storage',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Modelos de IA',
                    icon: Icons.psychology_rounded,
                    route: '/admin/ai-models',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Supervisión Técnica',
                    icon: Icons.dns_rounded,
                    route: '/admin/system-health',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Incidencias',
                    icon: Icons.warning_amber_rounded,
                    route: '/admin/incidents',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Auditoría y Seguridad',
                    icon: Icons.policy_rounded,
                    route: '/admin/audit',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Configuración General',
                    icon: Icons.tune_rounded,
                    route: '/admin/settings',
                  ),
                  _buildNavItem(
                    context,
                    title: 'Perfil y Acceso',
                    icon: Icons.badge_rounded,
                    route: '/admin/profile',
                  ),
                ],
              ],
            ),
          ),

          const Divider(color: Color(0xFF334155), height: 1),

          // User Profile Card & 1-Click Role Switcher
          Container(
            padding: const EdgeInsets.all(16),
            color: const Color(0xFF0F172A),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: isAdmin
                          ? AppColors.primary
                          : isLaboratory
                              ? const Color(0xFF0D9488)
                              : const Color(0xFF0284C7),
                      child: Icon(
                        isAdmin
                            ? Icons.admin_panel_settings
                            : isLaboratory
                                ? Icons.biotech_rounded
                                : Icons.medical_information,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.fullName ?? 'Dra. Camila Valenzuela',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            user?.roleDisplayName ?? 'Médico Especialista',
                            style: const TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              color: Color(0xFF38BDF8),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.logout_rounded, size: 18, color: Color(0xFF94A3B8)),
                      tooltip: 'Cerrar Sesión',
                      onPressed: () {
                        authProvider.logout();
                        context.go('/login');
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // 4-Way Quick Profile Switcher
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: Row(
                    children: [
                      _buildRoleButton(
                        label: 'Médico',
                        icon: Icons.health_and_safety,
                        isSelected: !isAdmin && !isLaboratory && !(user?.isPatient ?? false),
                        onTap: () {
                          authProvider.switchRole('doctor');
                          context.go('/dashboard');
                        },
                      ),
                      const SizedBox(width: 3),
                      _buildRoleButton(
                        label: 'Admin',
                        icon: Icons.shield,
                        isSelected: isAdmin,
                        onTap: () {
                          authProvider.switchRole('admin');
                          context.go('/admin');
                        },
                      ),
                      const SizedBox(width: 3),
                      _buildRoleButton(
                        label: 'Lab',
                        icon: Icons.biotech_rounded,
                        isSelected: isLaboratory,
                        onTap: () {
                          authProvider.switchRole('laboratory');
                          context.go('/lab/dashboard');
                        },
                      ),
                      const SizedBox(width: 3),
                      _buildRoleButton(
                        label: 'Paciente',
                        icon: Icons.person_pin_circle_rounded,
                        isSelected: user?.isPatient ?? false,
                        onTap: () {
                          authProvider.switchRole('patient');
                          context.go('/patient/home');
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

  Widget _buildRoleButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 11,
                color: isSelected ? Colors.white : const Color(0xFF94A3B8),
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 10.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, top: 8, bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: Color(0xFF64748B),
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context, {
    required String title,
    required IconData icon,
    required String route,
    String? badge,
  }) {
    final isSelected = (route == '/admin' || route == '/dashboard' || route == '/lab/dashboard')
        ? currentRoute == route
        : currentRoute.startsWith(route);

    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: InkWell(
        onTap: () {
          if (isDrawer) {
            Navigator.of(context).maybePop();
          }
          context.go(route);
        },
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    colors: [Color(0xFF00A8B5), Color(0xFF004D8D)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  )
                : null,
            color: isSelected ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: isSelected ? Colors.white : const Color(0xFF94A3B8),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : const Color(0xFFCBD5E1),
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF38BDF8),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
