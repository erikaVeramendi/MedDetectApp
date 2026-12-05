import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../core/voice/global_voice_overlay.dart';
import '../../../auth/presentation/auth_provider.dart';
import '../../data/patient_portal_repository.dart';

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

  int _selectedBottomIndex(String route) {
    if (route.startsWith('/patient/appointments') || route.startsWith('/patient/consultations')) return 1;
    if (route.startsWith('/patient/evolution')) return 2;
    if (route.startsWith('/patient/studies') || route.startsWith('/patient/documents')) return 3;
    if (route.startsWith('/patient/profile') || route.startsWith('/patient/health')) return 4;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final portalRepo = context.watch<PatientPortalRepository>();
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;
    if (user != null && user.isPatient) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        portalRepo.setActivePatientId(user.effectivePatientId);
      });
    }

    final profile = portalRepo.profile;
    final unreadNotifs = portalRepo.unreadNotificationsCount;
    final isHighContrast = profile.highContrast;
    final navIndex = _selectedBottomIndex(currentRoute);

    return GlobalVoiceOverlay(
      currentRoute: currentRoute,
      child: Scaffold(
        backgroundColor: isHighContrast ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: isHighContrast ? const Color(0xFF1E293B) : Colors.white,
          foregroundColor: isHighContrast ? Colors.white : const Color(0xFF0F172A),
          elevation: 0.8,
          titleSpacing: 4,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: isHighContrast ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: isHighContrast ? const Color(0xFFCBD5E1) : const Color(0xFF64748B),
                  ),
                ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Tamaño de letra accesible',
              onPressed: () {
                final curr = portalRepo.profile.fontSizeScale;
                final next = curr >= 1.25 ? 1.0 : curr + 0.12;
                portalRepo.setFontSizeScale(next);
              },
              icon: const Icon(Icons.format_size_rounded, size: 20),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  tooltip: 'Notificaciones',
                  icon: const Icon(Icons.notifications_outlined, size: 22),
                  onPressed: () => context.go('/patient/notifications'),
                ),
                if (unreadNotifs > 0)
                  Positioned(
                    right: 7,
                    top: 7,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEF4444),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$unreadNotifs',
                        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
            if (actions != null) ...actions!,
          ],
        ),
        drawer: _buildMobileDrawer(context, portalRepo, authProvider, currentRoute),
        body: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(profile.fontSizeScale),
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 76),
            child: body,
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: navIndex,
          height: 66,
          backgroundColor: isHighContrast ? const Color(0xFF1E293B) : Colors.white,
          indicatorColor: const Color(0xFFCCFBF1),
          onDestinationSelected: (idx) {
            switch (idx) {
              case 0:
                context.go('/patient/home');
                break;
              case 1:
                context.go('/patient/appointments');
                break;
              case 2:
                context.go('/patient/evolution');
                break;
              case 3:
                context.go('/patient/studies');
                break;
              case 4:
                context.go('/patient/profile');
                break;
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded, color: Color(0xFF0F766E)),
              label: 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.event_note_outlined),
              selectedIcon: Icon(Icons.event_note_rounded, color: Color(0xFF0F766E)),
              label: 'Citas',
            ),
            NavigationDestination(
              icon: Icon(Icons.trending_up_outlined),
              selectedIcon: Icon(Icons.trending_up_rounded, color: Color(0xFF0F766E)),
              label: 'Evolución',
            ),
            NavigationDestination(
              icon: Icon(Icons.biotech_outlined),
              selectedIcon: Icon(Icons.biotech_rounded, color: Color(0xFF0F766E)),
              label: 'Estudios',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded, color: Color(0xFF0F766E)),
              label: 'Perfil',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileDrawer(
    BuildContext context,
    PatientPortalRepository portalRepo,
    AuthProvider authProvider,
    String route,
  ) {
    return Drawer(
      backgroundColor: const Color(0xFF0F172A),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFF1E293B))),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: const Color(0xFF0D9488),
                    child: Text(
                      portalRepo.profile.fullName.isNotEmpty ? portalRepo.profile.fullName[0] : 'P',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          portalRepo.profile.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        Text(
                          'Ficha ${portalRepo.profile.medicalRecordNumber}',
                          style: const TextStyle(color: Color(0xFF2DD4BF), fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                children: [
                  _drawerItem(context, 'Inicio', Icons.home_rounded, '/patient/home', route),
                  _drawerItem(context, 'Mis citas y solicitudes', Icons.event_available_rounded, '/patient/appointments', route),
                  _drawerItem(context, 'Mi historial médico', Icons.favorite_rounded, '/patient/health', route),
                  _drawerItem(context, 'Mis atenciones e indicaciones', Icons.medical_services_rounded, '/patient/consultations', route),
                  _drawerItem(context, 'Mi evolución y síntomas', Icons.trending_up_rounded, '/patient/evolution', route),
                  _drawerItem(context, 'Mis estudios publicados', Icons.biotech_rounded, '/patient/studies', route),
                  _drawerItem(context, 'Mis documentos y recetas', Icons.folder_shared_rounded, '/patient/documents', route),
                  _drawerItem(context, 'Centros de salud y educación', Icons.local_hospital_rounded, '/patient/centers', route),
                  _drawerItem(context, 'Asistente Pulmi IA', Icons.smart_toy_rounded, '/patient/avatar', route),
                  _drawerItem(context, 'Notificaciones', Icons.notifications_rounded, '/patient/notifications', route),
                  _drawerItem(context, 'Mi perfil y accesibilidad', Icons.person_rounded, '/patient/profile', route),
                  _drawerItem(context, 'Privacidad y consentimiento voz', Icons.shield_rounded, '/patient/privacy', route),
                  _drawerItem(context, 'Ayuda y comandos de voz', Icons.help_outline_rounded, '/patient/help', route),
                ],
              ),
            ),
            const Divider(color: Color(0xFF1E293B), height: 1),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Color(0xFFF87171)),
              title: const Text('Cerrar sesión', style: TextStyle(color: Color(0xFFF87171), fontWeight: FontWeight.w700)),
              onTap: () async {
                Navigator.of(context).pop();
                await authProvider.logout();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerItem(BuildContext context, String label, IconData icon, String target, String current) {
    final selected = current == target;
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      tileColor: selected ? const Color(0xFF0D9488) : Colors.transparent,
      leading: Icon(icon, color: selected ? Colors.white : const Color(0xFF94A3B8), size: 20),
      title: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : const Color(0xFFE2E8F0),
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          fontSize: 13,
        ),
      ),
      onTap: () {
        Navigator.of(context).pop();
        context.go(target);
      },
    );
  }
}
