import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/services/local_notification_service.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/mobile_ui_kit.dart';
import '../../appointments/data/appointments_repository.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../medical_images/data/medical_study_repository.dart';
import '../../medical_images/domain/medical_study_model.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';

class ClinicalDashboardScreen extends StatefulWidget {
  const ClinicalDashboardScreen({super.key});

  @override
  State<ClinicalDashboardScreen> createState() => _ClinicalDashboardScreenState();
}

class _ClinicalDashboardScreenState extends State<ClinicalDashboardScreen> {
  List<PatientModel> _patients = [];
  List<MedicalStudyModel> _studies = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    final apptsRepo = context.read<AppointmentsRepository>();
    final results = await Future.wait([
      PatientRepository.instance.getPatients(),
      MedicalStudyRepository.instance.fetchStudies(),
      apptsRepo.syncAppointments(),
      LocalNotificationService.instance.syncAndDeliverUnread(),
    ]);
    if (!mounted) return;
    setState(() {
      _patients = results[0] as List<PatientModel>;
      _studies = results[1] as List<MedicalStudyModel>;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    final appts = context.watch<AppointmentsRepository>().upcomingForDoctor();

    final alertPatients = _patients
        .where((p) =>
            p.trackingStatus.toLowerCase().contains('alerta') ||
            p.trackingStatus.toLowerCase().contains('vigilancia') ||
            p.status == 'in_treatment')
        .toList();
    final pendingStudies = _studies
        .where((s) => (s.doctorReviewStatus ?? 'Pendiente').toLowerCase().contains('pendiente'))
        .toList();

    return AppScaffold(
      currentRoute: '/dashboard',
      title: 'Inicio clínico',
      actions: [
        IconButton(
          tooltip: 'Cerrar sesión',
          icon: const Icon(Icons.logout_rounded, size: 21),
          onPressed: () async {
            await auth.logout();
            if (context.mounted) context.go('/login');
          },
        ),
      ],
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Text(
              user?.fullName ?? 'Profesional Médico',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: MobileColors.ink,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              user?.institution ?? 'Servicio de Neumología',
              style: const TextStyle(fontSize: 13, color: MobileColors.inkSecondary),
            ),
            const SizedBox(height: 18),

            // Resumen numérico sobrio 2x2
            Row(
              children: [
                Expanded(
                  child: _KpiTile(
                    label: 'Pacientes',
                    value: '${_patients.length}',
                    color: MobileColors.navy,
                    onTap: () => context.go('/patients'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KpiTile(
                    label: 'Alertas activas',
                    value: '${alertPatients.length}',
                    color: alertPatients.isNotEmpty ? MobileColors.danger : MobileColors.success,
                    onTap: () => context.go('/patients'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _KpiTile(
                    label: 'IA por convalidar',
                    value: '${pendingStudies.length}',
                    color: pendingStudies.isNotEmpty ? MobileColors.warning : MobileColors.success,
                    onTap: () => context.go('/ai-analysis'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KpiTile(
                    label: 'Citas en agenda',
                    value: '${appts.length}',
                    color: MobileColors.primary,
                    onTap: () => context.go('/doctor/agenda'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Pacientes en alerta prioritaria
            SectionTitle(
              title: 'Atención prioritaria',
              actionLabel: 'Ver todos',
              onAction: () => context.go('/patients'),
            ),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
            else if (alertPatients.isEmpty)
              const EmptyBox(
                icon: Icons.check_circle_outline_rounded,
                title: 'Sin alertas críticas activas',
                subtitle: 'Todos los pacientes en seguimiento se encuentran estables.',
              )
            else
              ...alertPatients.take(4).map(
                (p) => CleanCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  onTap: () => context.go('/patients/${p.id}'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: MobileColors.ink),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${p.age} años • ${p.medicalRecordNumber}',
                              style: const TextStyle(fontSize: 12, color: MobileColors.inkSecondary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              p.trackingStatus,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, color: MobileColors.danger, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: MobileColors.inkMuted),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 20),

            // Próximas citas
            SectionTitle(
              title: 'Próximas citas',
              actionLabel: 'Abrir agenda',
              onAction: () => context.go('/doctor/agenda'),
            ),
            if (appts.isEmpty)
              const EmptyBox(
                icon: Icons.calendar_today_outlined,
                title: 'Agenda libre',
                subtitle: 'No hay citas pendientes programadas.',
              )
            else
              ...appts.take(3).map(
                (a) => CleanCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  onTap: () => context.go('/patients/${a.patientId}'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.patientName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: MobileColors.ink),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${DateFormat('dd/MM • HH:mm').format(a.scheduledAt)} — ${a.reason}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: a.statusLabel,
                        color: a.status == 'requested' ? MobileColors.warning : MobileColors.primary,
                        background: a.status == 'requested' ? MobileColors.warningSoft : MobileColors.primarySoft,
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

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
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
          Text(
            value,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color, letterSpacing: -0.5),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
