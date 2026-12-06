import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../core/widgets/mobile_ui_kit.dart';
import '../../../auth/presentation/auth_provider.dart';
import '../../data/patient_portal_repository.dart';
import '../layout/patient_scaffold.dart';

class PatientProfileScreen extends StatelessWidget {
  const PatientProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final auth = context.watch<AuthProvider>();
    final profile = repo.profile;

    return PatientScaffold(
      currentRoute: '/patient/profile',
      title: 'Perfil',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          CleanCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: MobileColors.primarySoft,
                  child: Text(
                    profile.fullName.isNotEmpty ? profile.fullName[0].toUpperCase() : 'P',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: MobileColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.fullName,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MobileColors.ink),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Ficha ${profile.medicalRecordNumber} • ${profile.nationalId}',
                        style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
                      ),
                      Text(
                        profile.email,
                        style: const TextStyle(fontSize: 12, color: MobileColors.inkMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          const SectionTitle(title: 'Accesos de salud'),
          CleanCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _menuRow(
                  icon: Icons.local_hospital_outlined,
                  title: 'Centros de salud y guía respiratoria',
                  onTap: () => context.go('/patient/centers'),
                ),
                const Divider(height: 1, color: MobileColors.border),
                _menuRow(
                  icon: Icons.notifications_none_rounded,
                  title: 'Notificaciones y recordatorios',
                  onTap: () => context.go('/patient/notifications'),
                ),
                const Divider(height: 1, color: MobileColors.border),
                _menuRow(
                  icon: Icons.favorite_border_rounded,
                  title: 'Mi historial médico autorizado',
                  onTap: () => context.go('/patient/health'),
                ),
                const Divider(height: 1, color: MobileColors.border),
                _menuRow(
                  icon: Icons.shield_outlined,
                  title: 'Privacidad y consentimiento de voz',
                  onTap: () => context.go('/patient/privacy'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          const SectionTitle(title: 'Accesibilidad'),
          CleanCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tamaño de texto',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: MobileColors.ink),
                      ),
                    ),
                    Text(
                      '${(profile.fontSizeScale * 100).round()}%',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: MobileColors.primary),
                    ),
                  ],
                ),
                Slider(
                  value: profile.fontSizeScale.clamp(0.95, 1.3),
                  min: 0.95,
                  max: 1.3,
                  divisions: 7,
                  activeColor: MobileColors.primary,
                  onChanged: repo.setFontSizeScale,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: MobileColors.danger,
                side: const BorderSide(color: Color(0xFFFECACA)),
                backgroundColor: MobileColors.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                await auth.logout();
                if (context.mounted) context.go('/login');
              },
              icon: const Icon(Icons.logout_rounded, size: 19),
              label: const Text('Cerrar sesión', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuRow({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: MobileColors.primary, size: 21),
      title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: MobileColors.ink)),
      trailing: const Icon(Icons.chevron_right_rounded, color: MobileColors.inkMuted),
      onTap: onTap,
    );
  }
}
