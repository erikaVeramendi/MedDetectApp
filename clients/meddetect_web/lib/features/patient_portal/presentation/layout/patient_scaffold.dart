import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../data/patient_portal_repository.dart';
import '../assistant/meddetect_assistant_provider.dart';
import '../assistant/meddetect_assistant_widget.dart';
import '../../../auth/presentation/auth_provider.dart';
import '../../../../core/widgets/meddetect_brand_logo.dart';

class PatientScaffold extends StatelessWidget {
  final Widget body;
  final String currentRoute;
  final String title;
  final String? subtitle;
  final List<Widget>? actions;

  const PatientScaffold({
    super.key,
    required this.body,
    required this.currentRoute,
    required this.title,
    this.subtitle,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final portalRepo = context.watch<PatientPortalRepository>();
    final assistant = context.watch<MedDetectAssistantProvider>();
    final authProvider = context.watch<AuthProvider>();
    final profile = portalRepo.profile;
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width >= 960;

    final unreadNotifs = portalRepo.unreadNotificationsCount;
    final isHighContrast = profile.highContrast;

    return Scaffold(
      backgroundColor: isHighContrast ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      drawer: isDesktop ? null : _buildDrawer(context, portalRepo, currentRoute),
      body: Stack(
        children: [
          Row(
            children: [
              // Desktop Sidebar Navigation
              if (isDesktop)
                _buildSidebar(context, portalRepo, currentRoute),

              // Main Patient Screen Area
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Bar
                    _buildHeaderBar(context, portalRepo, assistant, authProvider, isDesktop, unreadNotifs),

                    // Main Content (con margen inferior de 100px en pantallas con asistente flotante)
                    Expanded(
                      child: MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(profile.fontSizeScale),
                        ),
                        child: Padding(
                          padding: EdgeInsets.only(bottom: currentRoute == '/patient/avatar' ? 0 : 100),
                          child: body,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Transversal Floating MedDetect Assistant with integrated Avatar (oculto en la pantalla dedicada de Pulmi para no superponer dos avatares)
          if (currentRoute != '/patient/avatar')
            const MedDetectAssistantWidget(),
        ],
      ),
    );
  }

  Widget _buildHeaderBar(
    BuildContext context,
    PatientPortalRepository portalRepo,
    MedDetectAssistantProvider assistant,
    AuthProvider authProvider,
    bool isDesktop,
    int unreadNotifs,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactHeader = constraints.maxWidth < 680;
        return Container(
          height: 68,
          padding: EdgeInsets.symmetric(horizontal: isCompactHeader ? 12 : 20),
          decoration: BoxDecoration(
            color: Colors.white,
            border: const Border(
              bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              if (!isDesktop) ...[
                Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(Icons.menu_rounded, color: Color(0xFF2E4057)),
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                  ),
                ),
                const SizedBox(width: 4),
              ],

              // Title & Subtitle
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isCompactHeader ? 15.5 : 17.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1E293B),
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        if (!isCompactHeader) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFCCFBF1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Portal del Paciente',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F766E),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (subtitle != null && !isCompactHeader) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Accessibility Quick Controls: Font Scale (hidden on compact mobile)
              if (!isCompactHeader) ...[
                Tooltip(
                  message: 'Ajustar tamaño de texto',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () {
                          final current = portalRepo.profile.fontSizeScale;
                          if (current > 0.9) portalRepo.setFontSizeScale(current - 0.1);
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('A-', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () {
                          final current = portalRepo.profile.fontSizeScale;
                          if (current < 1.35) portalRepo.setFontSizeScale(current + 0.1);
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('A+', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                // High contrast toggle
                Tooltip(
                  message: 'Modo alto contraste',
                  child: IconButton(
                    icon: Icon(
                      portalRepo.profile.highContrast ? Icons.contrast_rounded : Icons.contrast_outlined,
                      color: portalRepo.profile.highContrast ? const Color(0xFF0D9488) : const Color(0xFF64748B),
                      size: 20,
                    ),
                    onPressed: portalRepo.toggleHighContrast,
                  ),
                ),
              ],

          // Notifications bell with badge
          Tooltip(
            message: 'Ver mis notificaciones',
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_outlined, color: Color(0xFF334155), size: 22),
                  onPressed: () => context.go('/patient/notifications'),
                ),
                if (unreadNotifs > 0)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEF4444),
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text(
                        '$unreadNotifs',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(width: 6),

          // User Menu & Role Switcher
          PopupMenuButton<String>(
            tooltip: 'Opciones de cuenta y perfil',
            offset: const Offset(0, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: const Color(0xFF0D9488),
                  child: Text(
                    portalRepo.profile.fullName.substring(0, 1),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
                if (isDesktop) ...[
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        portalRepo.profile.fullName.split(' ').take(2).join(' '),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                      const Text(
                        'Paciente verificado',
                        style: TextStyle(fontSize: 10.5, color: Color(0xFF0D9488), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, color: Color(0xFF64748B), size: 18),
                ],
              ],
            ),
            onSelected: (val) {
              if (val == 'profile') {
                context.go('/patient/profile');
              } else if (val == 'privacy') {
                context.go('/patient/privacy');
              } else if (val == 'help') {
                context.go('/patient/help');
              } else if (val == 'role_doctor') {
                authProvider.switchRole('doctor');
                context.go('/dashboard');
              } else if (val == 'role_admin') {
                authProvider.switchRole('admin');
                context.go('/admin');
              } else if (val == 'role_lab') {
                authProvider.switchRole('lab');
                context.go('/lab/dashboard');
              } else if (val == 'logout') {
                authProvider.logout();
                context.go('/login');
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'header_info',
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(portalRepo.profile.fullName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E293B))),
                    Text('Ficha: ${portalRepo.profile.medicalRecordNumber}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    const Divider(height: 12),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'profile',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.person_outline, size: 18),
                  title: Text('Mi perfil y preferencias'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'privacy',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.shield_outlined, size: 18),
                  title: Text('Privacidad y consentimientos'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'help',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.help_outline_rounded, size: 18),
                  title: Text('Ayuda y tutoriales'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'roles_title',
                enabled: false,
                child: Text('CAMBIAR DE VISTA (PRUEBAS):', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF94A3B8))),
              ),
              const PopupMenuItem(
                value: 'role_doctor',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.medical_services_outlined, size: 17, color: Color(0xFF2563EB)),
                  title: Text('Vista Médico'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'role_admin',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.admin_panel_settings_outlined, size: 17, color: Color(0xFFDC2626)),
                  title: Text('Vista Administrador'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'role_lab',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.biotech_outlined, size: 17, color: Color(0xFF0D9488)),
                  title: Text('Vista Laboratorio'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.logout_rounded, size: 18, color: Color(0xFFDC2626)),
                  title: Text('Cerrar sesión', style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),

          if (actions != null) ...[
            const SizedBox(width: 8),
            ...actions!,
          ],
        ],
      ),
    );
      },
    );
  }

  Widget _buildSidebar(BuildContext context, PatientPortalRepository portalRepo, String route) {
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: Color(0xFF1E293B), // Midnight slate
        border: Border(
          right: BorderSide(color: Color(0xFF334155), width: 1),
        ),
      ),
      child: Column(
        children: [
          // Logo & Branding Oficial de MedDetect
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            child: Row(
              children: [
                const MedDetectBrandLogo.icon(size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RichText(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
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
                      const Text(
                        'Portal del Paciente',
                        style: TextStyle(
                          color: Color(0xFF24CFCF),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(color: Color(0xFF334155), height: 1),

          // Section Items (Sin números, claro y directo)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              children: [
                _buildNavItem(context, 'Inicio', Icons.home_rounded, '/patient/home', route),
                _buildNavItem(context, 'Mi perfil', Icons.person_rounded, '/patient/profile', route),
                _buildNavItem(context, 'Mi salud', Icons.favorite_rounded, '/patient/health', route),
                _buildNavItem(context, 'Mis consultas', Icons.medical_services_rounded, '/patient/consultations', route),
                _buildNavItem(
                  context,
                  'Mis estudios',
                  Icons.biotech_rounded,
                  '/patient/studies',
                  route,
                  badge: '${portalRepo.availableStudiesCount} listo',
                  badgeColor: const Color(0xFF10B981),
                ),
                _buildNavItem(
                  context,
                  'Mi evolución',
                  Icons.trending_up_rounded,
                  '/patient/evolution',
                  route,
                  badge: 'Hoy',
                  badgeColor: const Color(0xFFF59E0B),
                ),
                _buildNavItem(
                  context,
                  'Pulmi',
                  Icons.smart_toy_rounded,
                  '/patient/avatar',
                  route,
                  badge: 'Experto IA',
                  badgeColor: const Color(0xFF2DD4BF),
                ),
                _buildNavItem(context, 'Mis documentos', Icons.folder_shared_rounded, '/patient/documents', route),
                _buildNavItem(
                  context,
                  'Notificaciones',
                  Icons.notifications_rounded,
                  '/patient/notifications',
                  route,
                  badge: portalRepo.unreadNotificationsCount > 0 ? '${portalRepo.unreadNotificationsCount}' : null,
                  badgeColor: const Color(0xFFEF4444),
                ),
                _buildNavItem(context, 'Privacidad y seguridad', Icons.shield_rounded, '/patient/privacy', route),
                _buildNavItem(context, 'Ayuda y soporte', Icons.accessibility_new_rounded, '/patient/help', route),
              ],
            ),
          ),

          // Bottom card: Doctor attribution
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF334155)),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(0xFF0D9488),
                  child: Icon(Icons.health_and_safety_rounded, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Dra. C. Valenzuela',
                        style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Tu médico tratante',
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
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

  Widget _buildDrawer(BuildContext context, PatientPortalRepository portalRepo, String route) {
    return Drawer(
      backgroundColor: const Color(0xFF1E293B),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: const [
                  Icon(Icons.monitor_heart, color: Color(0xFF2DD4BF), size: 24),
                  SizedBox(width: 10),
                  Text('MedDetect Paciente', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const Divider(color: Color(0xFF334155)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  _buildNavItem(context, 'Inicio', Icons.home_rounded, '/patient/home', route, isDrawer: true),
                  _buildNavItem(context, 'Mi perfil', Icons.person_rounded, '/patient/profile', route, isDrawer: true),
                  _buildNavItem(context, 'Mi salud', Icons.favorite_rounded, '/patient/health', route, isDrawer: true),
                  _buildNavItem(context, 'Mis consultas', Icons.medical_services_rounded, '/patient/consultations', route, isDrawer: true),
                  _buildNavItem(context, 'Mis estudios', Icons.biotech_rounded, '/patient/studies', route, isDrawer: true),
                  _buildNavItem(context, 'Mi evolución', Icons.trending_up_rounded, '/patient/evolution', route, isDrawer: true),
                  _buildNavItem(context, 'Pulmi', Icons.smart_toy_rounded, '/patient/avatar', route, isDrawer: true),
                  _buildNavItem(context, 'Mis documentos', Icons.folder_shared_rounded, '/patient/documents', route, isDrawer: true),
                  _buildNavItem(context, 'Notificaciones', Icons.notifications_rounded, '/patient/notifications', route, isDrawer: true),
                  _buildNavItem(context, 'Privacidad y seguridad', Icons.shield_rounded, '/patient/privacy', route, isDrawer: true),
                  _buildNavItem(context, 'Ayuda y accesibilidad', Icons.accessibility_new_rounded, '/patient/help', route, isDrawer: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    String title,
    IconData icon,
    String targetRoute,
    String currentRoute, {
    String? badge,
    Color? badgeColor,
    bool isDrawer = false,
  }) {
    final isSelected = currentRoute == targetRoute;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          onTap: () {
            if (isDrawer) {
              Navigator.of(context).maybePop();
            }
            if (targetRoute == '/patient/avatar') {
              context.read<MedDetectAssistantProvider>().closePanel();
            }
            context.go(targetRoute);
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF0D9488) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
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
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? Colors.white : const Color(0xFFE2E8F0),
                    ),
                  ),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: (badgeColor ?? const Color(0xFF0D9488)).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: badgeColor ?? const Color(0xFF0D9488), width: 0.8),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: badgeColor ?? const Color(0xFF0D9488),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
