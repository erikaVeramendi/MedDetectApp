import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../voice/global_voice_overlay.dart';
import 'mobile_ui_kit.dart';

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

  int _selectedIndex(String route) {
    if (route.startsWith('/patients')) return 1;
    if (route.startsWith('/doctor/agenda')) return 2;
    if (route.startsWith('/consultation')) return 3;
    if (route.startsWith('/ai-analysis') || route.startsWith('/studies')) return 4;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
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
            if (actions != null) ...actions!,
          ],
        ),
        body: body,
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
                icon: Icon(Icons.grid_view_outlined),
                selectedIcon: Icon(Icons.grid_view_rounded, color: MobileColors.primary),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Icon(Icons.people_outline_rounded),
                selectedIcon: Icon(Icons.people_rounded, color: MobileColors.primary),
                label: 'Pacientes',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_today_outlined),
                selectedIcon: Icon(Icons.calendar_today_rounded, color: MobileColors.primary),
                label: 'Agenda',
              ),
              NavigationDestination(
                icon: Icon(Icons.edit_note_outlined),
                selectedIcon: Icon(Icons.edit_note_rounded, color: MobileColors.primary),
                label: 'Consulta',
              ),
              NavigationDestination(
                icon: Icon(Icons.biotech_outlined),
                selectedIcon: Icon(Icons.biotech_rounded, color: MobileColors.primary),
                label: 'Estudios',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
