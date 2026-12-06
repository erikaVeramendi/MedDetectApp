import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../core/voice/global_voice_overlay.dart';
import '../../../../core/widgets/mobile_ui_kit.dart';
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

  int _selectedIndex(String route) {
    if (route.startsWith('/patient/appointments') || route.startsWith('/patient/consultations')) return 1;
    if (route.startsWith('/patient/evolution')) return 2;
    if (route.startsWith('/patient/studies') || route.startsWith('/patient/documents')) return 3;
    if (route.startsWith('/patient/notifications') ||
        route.startsWith('/patient/profile') ||
        route.startsWith('/patient/centers') ||
        route.startsWith('/patient/health')) {
      return 4;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final portalRepo = context.watch<PatientPortalRepository>();
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    if (user != null && user.isPatient) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        portalRepo.setActivePatientId(user.effectivePatientId);
      });
    }

    final unread = portalRepo.unreadNotificationsCount;
    final selectedIdx = _selectedIndex(currentRoute);

    return GlobalVoiceOverlay(
      currentRoute: currentRoute,
      child: Scaffold(
        backgroundColor: MobileColors.canvas,
        appBar: AppBar(
          backgroundColor: MobileColors.surface,
          foregroundColor: MobileColors.ink,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: MobileColors.border),
          ),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: MobileColors.ink,
              letterSpacing: -0.2,
            ),
          ),
          actions: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  tooltip: 'Notificaciones',
                  icon: const Icon(Icons.notifications_none_rounded, size: 23),
                  onPressed: () => context.go('/patient/notifications'),
                ),
                if (unread > 0)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: MobileColors.danger,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$unread',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
            if (actions != null) ...actions!,
          ],
        ),
        body: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(portalRepo.profile.fontSizeScale.clamp(0.95, 1.3)),
          ),
          child: body,
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: MobileColors.border)),
          ),
          child: NavigationBar(
            selectedIndex: selectedIdx,
            height: 64,
            backgroundColor: MobileColors.surface,
            indicatorColor: MobileColors.primarySoft,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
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
                selectedIcon: Icon(Icons.home_rounded, color: MobileColors.primary),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Icon(Icons.event_outlined),
                selectedIcon: Icon(Icons.event_rounded, color: MobileColors.primary),
                label: 'Citas',
              ),
              NavigationDestination(
                icon: Icon(Icons.monitor_heart_outlined),
                selectedIcon: Icon(Icons.monitor_heart_rounded, color: MobileColors.primary),
                label: 'Síntomas',
              ),
              NavigationDestination(
                icon: Icon(Icons.description_outlined),
                selectedIcon: Icon(Icons.description_rounded, color: MobileColors.primary),
                label: 'Estudios',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded, color: MobileColors.primary),
                label: 'Perfil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
