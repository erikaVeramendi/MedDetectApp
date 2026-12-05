import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/voice/global_voice_controller.dart';
import '../../data/patient_portal_repository.dart';
import '../assistant/meddetect_assistant_provider.dart';
import '../avatar/pulmi_avatar_widget.dart';
import '../layout/patient_scaffold.dart';

class PatientHomeScreen extends StatelessWidget {
  const PatientHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final assistant = context.watch<MedDetectAssistantProvider>();
    final profile = repo.profile;
    final notifications = repo.notifications.take(3).toList();

    return PatientScaffold(
      currentRoute: '/patient/home',
      title: 'Inicio',
      subtitle: 'Bienvenido a tu portal de salud respiratoria',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Welcome Card con diseño amigable y acciones directas
            _buildWelcomeBanner(context, profile, assistant),

            const SizedBox(height: 24),

            // Título de sección limpio y claro
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.dashboard_rounded, color: Color(0xFF0D9488), size: 20),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Tus pendientes y actividades',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Text(
                    'Ficha ${profile.medicalRecordNumber}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 4 Tarjetas de resumen amigables y directas
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;
                return GridView.count(
                  crossAxisCount: isWide ? 4 : (constraints.maxWidth >= 520 ? 2 : 1),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: isWide ? 1.05 : (constraints.maxWidth >= 520 ? 1.25 : 2.5),
                  children: [
                    _buildSummaryCard(
                      context,
                      title: 'Mis estudios',
                      message: '1 radiografía lista',
                      subtext: 'Revisada por tu doctora',
                      icon: Icons.biotech_rounded,
                      color: const Color(0xFF0D9488),
                      targetRoute: '/patient/studies',
                      actionLabel: 'Ver examen',
                    ),
                    _buildSummaryCard(
                      context,
                      title: 'Mi evolución',
                      message: '¿Cómo te sientes hoy?',
                      subtext: 'Registra tus síntomas',
                      icon: Icons.trending_up_rounded,
                      color: const Color(0xFFD97706),
                      targetRoute: '/patient/evolution',
                      actionLabel: 'Registrar hoy',
                    ),
                    _buildSummaryCard(
                      context,
                      title: 'Mis documentos',
                      message: 'Receta vigente',
                      subtext: 'Budesonida/Formoterol',
                      icon: Icons.folder_shared_rounded,
                      color: const Color(0xFF2563EB),
                      targetRoute: '/patient/documents',
                      actionLabel: 'Ver documentos',
                    ),
                    _buildSummaryCard(
                      context,
                      title: 'Mis consultas',
                      message: 'Indicaciones activas',
                      subtext: 'Plan de cuidado en curso',
                      icon: Icons.medical_services_rounded,
                      color: const Color(0xFF7C3AED),
                      targetRoute: '/patient/consultations',
                      actionLabel: 'Ver indicaciones',
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 28),

            // Dos columnas: Accesos útiles + Avisos recientes
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;
                return isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: _buildQuickActionsSection(context)),
                          const SizedBox(width: 20),
                          Expanded(flex: 2, child: _buildRecentNotificationsCard(context, notifications, repo)),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildQuickActionsSection(context),
                          const SizedBox(height: 20),
                          _buildRecentNotificationsCard(context, notifications, repo),
                        ],
                      );
              },
            ),

            const SizedBox(height: 24),

            // Mensaje de tranquilidad y seguridad
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: const [
                  Icon(Icons.shield_rounded, color: Color(0xFF0D9488), size: 22),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Portal seguro y confidencial. Toda la información clínica que ves aquí ha sido validada y autorizada por tu equipo de salud.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.4, fontWeight: FontWeight.w500),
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

  Widget _buildWelcomeBanner(BuildContext context, dynamic profile, MedDetectAssistantProvider assistant) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactBanner = constraints.maxWidth < 740;

        final pulmiPreview = GestureDetector(
          onTap: () => context.go('/patient/avatar'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PulmiAvatarWidget(
                size: isCompactBanner ? 220 : 250,
                mood: PulmiMood.happy,
                showInteractiveHud: true,
                onTap: () => context.go('/patient/avatar'),
              ),
            ],
          ),
        );

        final bannerInfo = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF2DD4BF)),
                  ),
                  child: const Text(
                    'Salud Pulmonar',
                    style: TextStyle(color: Color(0xFF2DD4BF), fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                const Text(
                  'Tratamiento al día',
                  style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 11.5, fontWeight: FontWeight.w500),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '¡Hola, ${profile.fullName.split(" ").first}! 👋',
              style: TextStyle(
                fontSize: isCompactBanner ? 22 : 26,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Consulta tus exámenes médicos, registra cómo te sientes hoy o interactúa en vivo con Pulmi, tu experto clínico en IA.',
              style: TextStyle(
                fontSize: 13.5,
                color: Color(0xFFE2E8F0),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => context.read<GlobalVoiceController>().startListeningExplicitly(),
                  icon: const Icon(Icons.mic_rounded, size: 18, color: Colors.white),
                  label: const Text('Controlar por Voz'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => context.go('/patient/appointments'),
                  icon: const Icon(Icons.event_available_rounded, size: 18),
                  label: const Text('Mis citas'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => context.go('/patient/evolution'),
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Registrar síntomas'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF334155),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => context.go('/patient/centers'),
                  icon: const Icon(Icons.local_hospital_rounded, size: 18),
                  label: const Text('Centros y guía'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E293B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ],
        );

        return Container(
          padding: EdgeInsets.all(isCompactBanner ? 18 : 24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF0F172A),
                Color(0xFF1E293B),
                Color(0xFF0F766E),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: isCompactBanner
              ? Column(
                  children: [
                    pulmiPreview,
                    const SizedBox(height: 14),
                    bannerInfo,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: bannerInfo),
                    const SizedBox(width: 24),
                    pulmiPreview,
                  ],
                ),
        );
      },
    );
  }

  Widget _buildSummaryCard(
    BuildContext context, {
    required String title,
    required String message,
    required String subtext,
    required IconData icon,
    required Color color,
    required String targetRoute,
    required String actionLabel,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () => context.go(targetRoute),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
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
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: color, size: 18),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtext,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      actionLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 13, color: color),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionsSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.touch_app_rounded, color: Color(0xFF0D9488), size: 20),
              SizedBox(width: 8),
              Text(
                'Accesos directos',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildQuickActionTile(
            context,
            icon: Icons.smart_toy_rounded,
            title: 'Mi Avatar Pulmi (Asistente y Bienestar)',
            subtitle: 'Conversa con Pulmi y haz ejercicios guiados de respiración',
            onTap: () => context.go('/patient/avatar'),
          ),
          const Divider(height: 16),
          _buildQuickActionTile(
            context,
            icon: Icons.image_search_rounded,
            title: 'Ver mi radiografía de tórax',
            subtitle: 'Con visor médico digital, zoom y explicación sencilla',
            onTap: () => context.go('/patient/studies'),
          ),
          const Divider(height: 16),
          _buildQuickActionTile(
            context,
            icon: Icons.medication_rounded,
            title: 'Ver mis medicamentos y recetas',
            subtitle: 'Budesonida/Formoterol activa y vigente',
            onTap: () => context.go('/patient/documents'),
          ),
          const Divider(height: 16),
          _buildQuickActionTile(
            context,
            icon: Icons.favorite_rounded,
            title: 'Consultar mi ficha y alergias',
            subtitle: 'Información y recomendaciones de seguridad',
            onTap: () => context.go('/patient/health'),
          ),
          const Divider(height: 16),
          _buildQuickActionTile(
            context,
            icon: Icons.help_outline_rounded,
            title: 'Preguntas frecuentes y ayuda',
            subtitle: 'Aprende a usar la plataforma paso a paso',
            onTap: () => context.go('/patient/help'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: const Color(0xFF0D9488), size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8), size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentNotificationsCard(BuildContext context, List<dynamic> notifications, PatientPortalRepository repo) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: const [
                    Icon(Icons.notifications_active_rounded, color: Color(0xFF0D9488), size: 20),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Avisos recientes',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => context.go('/patient/notifications'),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                child: const Text('Ver todas', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (notifications.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No tienes avisos pendientes', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
            )
          else
            ...notifications.map((n) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () {
                      repo.markNotificationAsRead(n.id);
                      context.go(n.targetRoute);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: n.isRead ? const Color(0xFFF8FAFC) : const Color(0xFFF0FDFA),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: n.isRead ? const Color(0xFFE2E8F0) : const Color(0xFF99F6E4)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: n.categoryColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Icon(n.icon, size: 16, color: n.categoryColor),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n.title,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: n.isRead ? FontWeight.w600 : FontWeight.bold,
                                    color: const Color(0xFF1E293B),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  n.message,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
