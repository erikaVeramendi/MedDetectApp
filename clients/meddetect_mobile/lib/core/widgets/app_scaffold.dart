import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../features/auth/presentation/auth_provider.dart';
import '../voice/global_voice_overlay.dart';
import 'sidebar_navigation.dart';

class AppScaffold extends StatelessWidget {
  final Widget body;
  final String currentRoute;
  final String title;
  final String? subtitle;
  final List<Widget>? actions;

  const AppScaffold({
    super.key,
    required this.body,
    required this.currentRoute,
    required this.title,
    this.subtitle,
    this.actions,
  });

  int _doctorNavIndex(String route) {
    if (route.startsWith('/patients')) return 1;
    if (route.startsWith('/doctor/agenda')) return 2;
    if (route.startsWith('/consultation')) return 3;
    if (route.startsWith('/studies') || route.startsWith('/ai-analysis') || route.startsWith('/tracking')) return 4;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;
    final isAdmin = user?.isAdmin ?? false;
    final isLab = user?.isLaboratory ?? false;
    final showDoctorBottomBar = !isAdmin && !isLab;

    return GlobalVoiceOverlay(
      currentRoute: currentRoute,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.heading,
          elevation: 0.8,
          titleSpacing: 4,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.heading,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          actions: [
            if (showDoctorBottomBar && currentRoute != '/alerts-reports')
              IconButton(
                tooltip: 'Alertas clínicas pendientes',
                icon: const Icon(Icons.notifications_active_outlined, color: AppColors.heading),
                onPressed: () => context.go('/alerts-reports'),
              ),
            if (actions != null && actions!.isNotEmpty) ...actions!,
          ],
        ),
        drawer: Drawer(
          width: 280,
          backgroundColor: const Color(0xFF0F172A),
          child: SafeArea(
            child: SidebarNavigation(
              currentRoute: currentRoute,
              isDrawer: true,
            ),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.only(bottom: 76),
          child: body,
        ),
        bottomNavigationBar: showDoctorBottomBar
            ? NavigationBar(
                selectedIndex: _doctorNavIndex(currentRoute),
                height: 66,
                backgroundColor: Colors.white,
                indicatorColor: AppColors.primary.withValues(alpha: 0.14),
                onDestinationSelected: (idx) {
                  switch (idx) {
                    case 0:
                      context.go('/dashboard');
                      break;
                    case 1:
                      context.go('/patients');
                      break;
                    case 2:
                      context.go('/doctor/agenda');
                      break;
                    case 3:
                      context.go('/consultation/live');
                      break;
                    case 4:
                      context.go('/ai-analysis');
                      break;
                  }
                },
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard_rounded, color: AppColors.primary),
                    label: 'Inicio',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.people_outline_rounded),
                    selectedIcon: Icon(Icons.people_rounded, color: AppColors.primary),
                    label: 'Pacientes',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    selectedIcon: Icon(Icons.calendar_month_rounded, color: AppColors.primary),
                    label: 'Agenda',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.graphic_eq_rounded),
                    selectedIcon: Icon(Icons.mic_rounded, color: AppColors.primary),
                    label: 'Dictado',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.biotech_outlined),
                    selectedIcon: Icon(Icons.biotech_rounded, color: AppColors.primary),
                    label: 'IA / RX',
                  ),
                ],
              )
            : null,
      ),
    );
  }
}
