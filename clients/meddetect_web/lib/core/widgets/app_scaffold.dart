import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../features/auth/presentation/auth_provider.dart';
import '../../features/voice_dictation/presentation/doctor_voice_overlay.dart';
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

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 960;
    final isMobile = screenWidth < 600;

    return DoctorVoiceOverlay(
      child: Scaffold(
        backgroundColor: AppColors.background,
        drawer: isDesktop
            ? null
            : Drawer(
                width: 280,
                backgroundColor: const Color(0xFF0F172A),
                child: SafeArea(
                  child: SidebarNavigation(
                    currentRoute: currentRoute,
                    isDrawer: true,
                  ),
                ),
              ),
        body: Row(
          children: [
            // Left Navigation Sidebar (Desktop only; Mobile/Tablet uses Drawer)
            if (isDesktop) SidebarNavigation(currentRoute: currentRoute),

            // Main Content View
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Sleek Responsive Top Header Bar
                  Container(
                    constraints: const BoxConstraints(minHeight: 68),
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 28 : 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      border: const Border(
                        bottom: BorderSide(color: AppColors.border, width: 1),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isCompact = constraints.maxWidth < 760;

                        return Row(
                          children: [
                            if (!isDesktop) ...[
                              Builder(
                                builder: (ctx) => IconButton(
                                  icon: const Icon(
                                    Icons.menu_rounded,
                                    color: AppColors.heading,
                                  ),
                                  tooltip: 'Menú de navegación',
                                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],

                            // Page title & optional concise subtitle
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppTypography.fontFamily,
                                      fontSize: isMobile ? 16.5 : 20,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.heading,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  if (!isMobile &&
                                      subtitle != null &&
                                      subtitle!.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitle!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            const SizedBox(width: 8),

                            // Quick Action: Consulta Asistida por Voz (Médico) o Registrar Resultados (Laboratorio)
                            if ((user?.isLaboratory ?? false) &&
                                currentRoute != '/lab/results') ...[
                              ElevatedButton.icon(
                                onPressed: () => context.go('/lab/results'),
                                icon: const Icon(Icons.edit_note_rounded, size: 17),
                                label: Text(
                                  isCompact ? 'Resultados' : 'Registrar Resultados',
                                  style: const TextStyle(
                                    fontFamily: AppTypography.fontFamily,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0D9488),
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isMobile ? 10 : 16,
                                    vertical: 10,
                                  ),
                                  elevation: 1.5,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                ),
                              ),
                            ] else if (!(user?.isAdmin ?? false) &&
                                !(user?.isLaboratory ?? false) &&
                                currentRoute != '/consultation/live') ...[
                              ElevatedButton.icon(
                                onPressed: () => context.go('/consultation/live'),
                                icon: const Icon(Icons.graphic_eq_rounded, size: 17),
                                label: Text(
                                  isMobile
                                      ? 'Voz'
                                      : (isCompact
                                          ? 'Consulta Asistida'
                                          : 'Consulta Asistida por Voz'),
                                  style: const TextStyle(
                                    fontFamily: AppTypography.fontFamily,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0D9488),
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isMobile ? 10 : 16,
                                    vertical: 10,
                                  ),
                                  elevation: 1.5,
                                  shadowColor: const Color(0xFF0D9488).withValues(alpha: 0.35),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                ),
                              ),
                            ],

                            if (actions != null && actions!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                flex: 0,
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: actions!,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),

                  // Main Body View (con margen inferior para que el botón flotante de voz nunca se superponga)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 100),
                      child: body,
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
}
