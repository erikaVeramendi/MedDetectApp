import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/local_notification_service.dart';
import '../../../../core/voice/global_voice_controller.dart';
import '../../../../core/widgets/mobile_ui_kit.dart';
import '../../../appointments/data/appointments_repository.dart';
import '../../../auth/presentation/auth_provider.dart';
import '../../data/patient_portal_repository.dart';
import '../layout/patient_scaffold.dart';

class PatientHomeScreen extends StatefulWidget {
  const PatientHomeScreen({super.key});

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAll());
  }

  Future<void> _refreshAll() async {
    if (!mounted) return;
    final pid = context.read<AuthProvider>().currentUser?.effectivePatientId ?? 'pat_004';
    await Future.wait([
      context.read<PatientPortalRepository>().syncFromBackend(),
      context.read<AppointmentsRepository>().syncAppointments(patientId: pid),
      LocalNotificationService.instance.syncAndDeliverUnread(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final portal = context.watch<PatientPortalRepository>();
    final apptsRepo = context.watch<AppointmentsRepository>();
    final auth = context.watch<AuthProvider>();
    final pid = auth.currentUser?.effectivePatientId ?? 'pat_004';

    final profile = portal.profile;
    final firstName = profile.fullName.trim().split(' ').first;
    final nextAppt = apptsRepo.nextAppointmentForPatient(pid);
    final recentNotifs = portal.notifications.take(3).toList();
    final latestLog = portal.symptomLogs.isNotEmpty ? portal.symptomLogs.first : null;

    return PatientScaffold(
      currentRoute: '/patient/home',
      title: 'Inicio',
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            // Saludo sobrio
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hola, $firstName',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: MobileColors.ink,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Ficha ${profile.medicalRecordNumber}',
                        style: const TextStyle(fontSize: 13, color: MobileColors.inkSecondary),
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: latestLog?.perceivedEvolution ?? 'En control',
                  color: MobileColors.primary,
                  background: MobileColors.primarySoft,
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Tarjeta principal: Próxima cita + recordatorio real
            SectionTitle(
              title: 'Próxima cita',
              actionLabel: 'Ver todas',
              onAction: () => context.go('/patient/appointments'),
            ),
            if (nextAppt != null)
              CleanCard(
                onTap: () => context.go('/patient/appointments'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: MobileColors.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.event_rounded, color: MobileColors.primary, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat('EEE dd MMM • HH:mm', 'es').format(nextAppt.scheduledAt),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: MobileColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                nextAppt.doctorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, color: MobileColors.inkSecondary),
                              ),
                            ],
                          ),
                        ),
                        StatusPill(
                          label: nextAppt.statusLabel,
                          color: MobileColors.success,
                          background: MobileColors.successSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      nextAppt.reason,
                      style: const TextStyle(fontSize: 13, color: MobileColors.ink, height: 1.35),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: MobileColors.primary,
                          side: const BorderSide(color: MobileColors.border),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () async {
                          await LocalNotificationService.instance.showNotification(
                            idKey: 'rem_${nextAppt.id}',
                            title: 'Recordatorio de cita médica',
                            body:
                                '${DateFormat('dd/MM/yyyy HH:mm').format(nextAppt.scheduledAt)} con ${nextAppt.doctorName} (${nextAppt.modality}).',
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Recordatorio enviado a tus notificaciones.')),
                            );
                          }
                        },
                        icon: const Icon(Icons.notifications_active_outlined, size: 16),
                        label: const Text('Recordarme', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                  ],
                ),
              )
            else
              CleanCard(
                onTap: () => context.go('/patient/appointments'),
                child: const Row(
                  children: [
                    Icon(Icons.event_available_outlined, color: MobileColors.inkMuted),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'No tienes citas próximas. Toca aquí para solicitar una.',
                        style: TextStyle(fontSize: 13.5, color: MobileColors.inkSecondary),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: MobileColors.inkMuted),
                  ],
                ),
              ),

            const SizedBox(height: 22),

            // Accesos rápidos esenciales
            const SectionTitle(title: 'Acciones rápidas'),
            Row(
              children: [
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.monitor_heart_outlined,
                    label: 'Registrar síntomas',
                    subtitle: 'Seguimiento diario',
                    onTap: () => context.go('/patient/evolution'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.description_outlined,
                    label: 'Mis estudios',
                    subtitle: '${portal.studies.length} disponible(s)',
                    onTap: () => context.go('/patient/studies'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.local_hospital_outlined,
                    label: 'Centros y guía',
                    subtitle: 'Urgencias y cuidados',
                    onTap: () => context.go('/patient/centers'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickActionCard(
                    icon: Icons.mic_none_rounded,
                    label: 'Control por voz',
                    subtitle: 'Hablar instrucción',
                    onTap: () => context.read<GlobalVoiceController>().startListeningExplicitly(),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Notificaciones y recordatorios recientes
            SectionTitle(
              title: 'Notificaciones recientes',
              actionLabel: 'Ver todas',
              onAction: () => context.go('/patient/notifications'),
            ),
            if (recentNotifs.isEmpty)
              const EmptyBox(
                icon: Icons.notifications_none_rounded,
                title: 'Sin avisos pendientes',
                subtitle: 'Aquí aparecerán tus resultados publicados y recordatorios de control.',
              )
            else
              ...recentNotifs.map(
                (n) => CleanCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  onTap: () {
                    portal.markNotificationAsRead(n.id);
                    context.go(n.targetRoute);
                  },
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: n.isRead ? MobileColors.border : MobileColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              n.title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w700,
                                color: MobileColors.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              n.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: MobileColors.inkSecondary,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return CleanCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: MobileColors.primary, size: 22),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: MobileColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: MobileColors.inkSecondary),
          ),
        ],
      ),
    );
  }
}
