import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../../core/widgets/metric_card.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../consultation/data/consultation_repository.dart';
import '../../consultation/domain/consultation_model.dart';
import '../../laboratories/data/lab_order_repository.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';
import '../../voice_dictation/presentation/doctor_voice_service.dart';

class ClinicalDashboardScreen extends StatefulWidget {
  const ClinicalDashboardScreen({super.key});

  @override
  State<ClinicalDashboardScreen> createState() => _ClinicalDashboardScreenState();
}

class _ClinicalDashboardScreenState extends State<ClinicalDashboardScreen> {
  final PatientRepository _patientRepo = PatientRepository.instance;
  final ConsultationRepository _consultRepo = ConsultationRepository();

  @override
  void initState() {
    super.initState();
    _patientRepo.addListener(_refresh);
    _loadData();
  }

  @override
  void dispose() {
    _patientRepo.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _loadData() async {
    await _patientRepo.getPatients();
    await _consultRepo.getConsultations();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final labRepo = context.watch<LabOrderRepository>();
    final userName = user?.fullName ?? 'Dra. Camila Valenzuela';
    final isMobileScreen = MediaQuery.of(context).size.width < 600;

    final List<PatientModel> patients = _patientRepo.cachedPatients;
    final List<ConsultationModel> consultations = _consultRepo.cachedConsultations;
    final int labOrdersCount = labRepo.orders.length;

    final int criticalPatientsCount = patients.where((p) {
      final s = p.trackingStatus.toLowerCase();
      return s.contains('alerta') || s.contains('crític') || s.contains('89%') || s.contains('urgencia');
    }).length;

    final int pulmiReportsCount = consultations.where((c) {
      return c.chiefComplaint.toLowerCase().contains('pulmi') ||
          c.clinicalImpression.toLowerCase().contains('pulmi');
    }).length;

    return AppScaffold(
      currentRoute: '/dashboard',
      title: 'Panel Principal',
      actions: [
        ElevatedButton.icon(
          onPressed: () => context.go('/consultation/new'),
          icon: const Icon(Icons.add_rounded, size: 17),
          label: Text(isMobileScreen ? 'Consulta' : 'Nueva Consulta'),
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth;
          final isWide = maxW >= 960;
          final isTablet = maxW >= 580 && maxW < 960;
          final isMobile = maxW < 580;

          final kpi1 = MetricCard(
            title: 'Pacientes Activos',
            value: '${patients.length}',
            subtitle: 'Padrón en seguimiento',
            icon: Icons.people_alt_rounded,
            iconColor: AppColors.primary,
            iconBgColor: AppColors.surfaceBlue,
            onTap: () => context.go('/patients'),
          );
          final kpi2 = MetricCard(
            title: 'Consultas Médicas',
            value: '${consultations.length}',
            subtitle: 'Historial clínico',
            icon: Icons.medical_services_rounded,
            iconColor: const Color(0xFF0D9488),
            iconBgColor: const Color(0xFFF0FDFA),
            onTap: () => context.go('/consultations'),
          );
          final kpi3 = MetricCard(
            title: 'Laboratorios y Estudios',
            value: '$labOrdersCount',
            subtitle: 'Estudios, labs y análisis',
            icon: Icons.biotech_rounded,
            iconColor: const Color(0xFF6366F1),
            iconBgColor: const Color(0xFFEEF2FF),
            onTap: () => context.go('/laboratories'),
          );
          final kpi4 = MetricCard(
            title: 'Alertas e Informes',
            value: '${criticalPatientsCount + pulmiReportsCount}',
            subtitle: '$criticalPatientsCount prioritaria(s) • $pulmiReportsCount Pulmi',
            icon: Icons.notifications_active_rounded,
            iconColor: AppColors.critical,
            iconBgColor: AppColors.criticalSubtle,
            onTap: () => context.go('/alerts-reports'),
          );

          final patientsCard = Card(
            child: Padding(
              padding: EdgeInsets.all(isMobile ? 16 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceBlue,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.assignment_ind_rounded, color: AppColors.primary, size: 19),
                          ),
                          const SizedBox(width: 10),
                          const Text('Pacientes en Seguimiento', style: AppTypography.heading3),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () => context.go('/patients'),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                        label: const Text('Ver Todos'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.border),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: patients.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, index) {
                      final p = patients[index];
                      final isAlert = p.trackingStatus.toLowerCase().contains('alerta') ||
                          p.trackingStatus.toLowerCase().contains('89%');

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: isMobile
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 19,
                                        backgroundColor: isAlert ? AppColors.criticalSubtle : AppColors.surfaceBlue,
                                        child: Text(
                                          p.firstName.isNotEmpty ? p.firstName[0] : 'P',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: isAlert ? AppColors.critical : AppColors.primary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  p.fullName,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                    color: AppColors.heading,
                                                  ),
                                                ),
                                                ClinicalBadge(
                                                  label: p.medicalRecordNumber,
                                                  type: ClinicalBadgeType.neutral,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${p.age} años • ${p.trackingStatus}',
                                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () {
                                            context.read<DoctorVoiceService>().setActivePatient(p);
                                            context.go('/patients/${p.id}');
                                          },
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(vertical: 8),
                                            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                          ),
                                          child: const Text('Expediente'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: () {
                                            context.read<DoctorVoiceService>().setActivePatient(p);
                                            context.go('/consultation/new');
                                          },
                                          style: ElevatedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(vertical: 8),
                                            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                          ),
                                          child: const Text('Atender'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              )
                            : Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: isAlert ? AppColors.criticalSubtle : AppColors.surfaceBlue,
                                    child: Text(
                                      p.firstName.isNotEmpty ? p.firstName[0] : 'P',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: isAlert ? AppColors.critical : AppColors.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                p.fullName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14.5,
                                                  color: AppColors.heading,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            ClinicalBadge(
                                              label: p.medicalRecordNumber,
                                              type: ClinicalBadgeType.neutral,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${p.age} años • ${p.trackingStatus}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  OutlinedButton(
                                    onPressed: () {
                                      context.read<DoctorVoiceService>().setActivePatient(p);
                                      context.go('/patients/${p.id}');
                                    },
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                    child: const Text('Expediente'),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: () {
                                      context.read<DoctorVoiceService>().setActivePatient(p);
                                      context.go('/consultation/new');
                                    },
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                    child: const Text('Atender'),
                                  ),
                                ],
                              ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );

          final recentConsultationsCard = Card(
            child: Padding(
              padding: EdgeInsets.all(isMobile ? 16 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDFA),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.history_edu_rounded, color: Color(0xFF0D9488), size: 19),
                            ),
                            const SizedBox(width: 10),
                            const Flexible(
                              child: Text(
                                'Consultas Recientes',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.heading3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/consultations'),
                        child: const Text('Historial'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.border),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: consultations.take(5).length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, index) {
                      final c = consultations[index];
                      final isPulmi = c.chiefComplaint.toLowerCase().contains('pulmi') ||
                          c.clinicalImpression.toLowerCase().contains('pulmi');
                      final dateStr = DateFormat('dd/MM HH:mm').format(c.dateTime);

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    c.patientName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: AppColors.heading,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ClinicalBadge(
                                  label: isPulmi ? 'PULMI IA' : dateStr,
                                  type: isPulmi ? ClinicalBadgeType.info : ClinicalBadgeType.neutral,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              c.chiefComplaint,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );

          return ListView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 14 : 30,
              vertical: isMobile ? 16 : 24,
            ),
            children: [
              // Banner Ejecutivo Moderno (Responsive)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 18 : 28,
                  vertical: isMobile ? 18 : 24,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF0369A1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.14),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Wrap(
                  spacing: 20,
                  runSpacing: 14,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: isWide ? 620 : maxW),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF38BDF8).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'RESUMEN EJECUTIVO',
                              style: TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Bienvenida, $userName',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              color: Colors.white,
                              fontSize: isMobile ? 20 : 25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${patients.length} pacientes activos • ${consultations.length} consultas registradas • $criticalPatientsCount caso(s) prioritario(s)',
                            style: const TextStyle(
                              color: Color(0xFFCBD5E1),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                      ),
                      child: Column(
                        crossAxisAlignment: isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Fecha Actual',
                            style: TextStyle(
                              color: Color(0xFF38BDF8),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('dd / MM / yyyy').format(DateTime.now()),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Indicadores Clave (4 columnas en Desktop, 2x2 en Tablet, 1 columna en Mobile)
              if (isWide)
                Row(
                  children: [
                    Expanded(child: kpi1),
                    const SizedBox(width: 16),
                    Expanded(child: kpi2),
                    const SizedBox(width: 16),
                    Expanded(child: kpi3),
                    const SizedBox(width: 16),
                    Expanded(child: kpi4),
                  ],
                )
              else if (isTablet)
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: kpi1),
                        const SizedBox(width: 14),
                        Expanded(child: kpi2),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(child: kpi3),
                        const SizedBox(width: 14),
                        Expanded(child: kpi4),
                      ],
                    ),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    kpi1,
                    const SizedBox(height: 12),
                    kpi2,
                    const SizedBox(height: 12),
                    kpi3,
                    const SizedBox(height: 12),
                    kpi4,
                  ],
                ),

              const SizedBox(height: 22),

              // Vista Dividida en Desktop, Apilada en Mobile/Tablet
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: patientsCard),
                    const SizedBox(width: 22),
                    Expanded(flex: 2, child: recentConsultationsCard),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    patientsCard,
                    const SizedBox(height: 18),
                    recentConsultationsCard,
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}
