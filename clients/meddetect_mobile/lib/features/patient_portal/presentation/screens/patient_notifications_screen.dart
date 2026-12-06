import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/local_notification_service.dart';
import '../../../../core/widgets/mobile_ui_kit.dart';
import '../../data/patient_portal_repository.dart';
import '../layout/patient_scaffold.dart';

class PatientNotificationsScreen extends StatefulWidget {
  const PatientNotificationsScreen({super.key});

  @override
  State<PatientNotificationsScreen> createState() => _PatientNotificationsScreenState();
}

class _PatientNotificationsScreenState extends State<PatientNotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PatientPortalRepository>().syncFromBackend();
        LocalNotificationService.instance.syncAndDeliverUnread();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final items = repo.notifications;
    final unread = repo.unreadNotificationsCount;

    return PatientScaffold(
      currentRoute: '/patient/notifications',
      title: 'Notificaciones',
      actions: [
        if (unread > 0)
          TextButton(
            onPressed: repo.markAllNotificationsAsRead,
            child: const Text('Leer todas', style: TextStyle(fontSize: 12.5, color: MobileColors.primary)),
          ),
      ],
      body: RefreshIndicator(
        onRefresh: () async {
          await repo.syncFromBackend();
          await LocalNotificationService.instance.syncAndDeliverUnread();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            CleanCard(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active_outlined, color: MobileColors.primary, size: 22),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Las alertas de citas y estudios llegan automáticamente a tu teléfono.',
                      style: TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary, height: 1.35),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await LocalNotificationService.instance.showNotification(
                        idKey: 'test_rem_${DateTime.now().millisecondsSinceEpoch}',
                        title: 'Recordatorio MedDetect',
                        body: 'Recuerda registrar tus síntomas de hoy y revisar tu próxima cita.',
                      );
                    },
                    child: const Text('Probar', style: TextStyle(fontSize: 12.5)),
                  ),
                ],
              ),
            ),

            if (items.isEmpty)
              const EmptyBox(
                icon: Icons.notifications_off_outlined,
                title: 'Sin notificaciones',
                subtitle: 'Te avisaremos cuando tengas resultados publicados o recordatorios de citas.',
              )
            else
              ...items.map(
                (n) => CleanCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  color: n.isRead ? MobileColors.surface : MobileColors.primarySoft.withValues(alpha: 0.45),
                  onTap: () {
                    repo.markNotificationAsRead(n.id);
                    context.go(n.targetRoute);
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              n.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w700,
                                color: MobileColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('dd/MM HH:mm').format(n.timestamp),
                            style: const TextStyle(fontSize: 11.5, color: MobileColors.inkMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        n.message,
                        style: const TextStyle(fontSize: 13, color: MobileColors.inkSecondary, height: 1.4),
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
