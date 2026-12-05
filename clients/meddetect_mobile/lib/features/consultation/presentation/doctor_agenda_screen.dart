import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/services/speech_service.dart';
import '../../../core/voice/global_voice_controller.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../appointments/data/appointments_repository.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';

class DoctorAgendaScreen extends StatefulWidget {
  const DoctorAgendaScreen({super.key});

  @override
  State<DoctorAgendaScreen> createState() => _DoctorAgendaScreenState();
}

class _DoctorAgendaScreenState extends State<DoctorAgendaScreen> {
  String _filter = 'all'; // 'all' | 'today' | 'week' | 'requested'

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AppointmentsRepository>().syncAppointments();
      }
    });
  }

  Future<void> _showScheduleModal(BuildContext context) async {
    final patients = await PatientRepository.instance.getPatients();
    if (!context.mounted || patients.isEmpty) return;

    PatientModel selectedPatient = patients.first;
    final reasonCtrl = TextEditingController(text: 'Control evolutivo neumológico');
    String modality = 'Presencial';
    DateTime selectedDate = DateTime.now().add(const Duration(days: 2));
    TimeOfDay selectedTime = const TimeOfDay(hour: 11, minute: 0);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Programar Control en Agenda Médica',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<PatientModel>(
                initialValue: selectedPatient,
                decoration: const InputDecoration(
                  labelText: 'Paciente',
                  border: OutlineInputBorder(),
                ),
                items: patients
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text('${p.fullName} (${p.medicalRecordNumber})', overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setSheetState(() => selectedPatient = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Motivo clínico del control',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: selectedDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 180)),
                        );
                        if (d != null) setSheetState(() => selectedDate = d);
                      },
                      icon: const Icon(Icons.calendar_month_rounded, size: 16),
                      label: Text(DateFormat('dd/MM/yyyy').format(selectedDate)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(context: ctx, initialTime: selectedTime);
                        if (t != null) setSheetState(() => selectedTime = t);
                      },
                      icon: const Icon(Icons.access_time_rounded, size: 16),
                      label: Text(selectedTime.format(ctx)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () async {
                  final dt = DateTime(
                    selectedDate.year,
                    selectedDate.month,
                    selectedDate.day,
                    selectedTime.hour,
                    selectedTime.minute,
                  );
                  Navigator.pop(ctx);
                  await context.read<AppointmentsRepository>().createAppointment(
                        patientId: selectedPatient.id,
                        patientName: selectedPatient.fullName,
                        scheduledAt: dt,
                        reason: reasonCtrl.text.trim(),
                        modality: modality,
                        channel: 'doctor_mobile_confirmed',
                      );
                },
                icon: const Icon(Icons.event_available_rounded),
                label: const Text('Confirmar y Agendar Cita', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppointmentsRepository>();
    final now = DateTime.now();
    final all = repo.upcomingForDoctor();

    final filtered = all.where((a) {
      if (_filter == 'today') {
        return a.scheduledAt.year == now.year &&
            a.scheduledAt.month == now.month &&
            a.scheduledAt.day == now.day;
      }
      if (_filter == 'week') {
        return a.scheduledAt.difference(now).inDays.abs() <= 7;
      }
      if (_filter == 'requested') {
        return a.status == 'requested';
      }
      return true;
    }).toList();

    return AppScaffold(
      currentRoute: '/doctor/agenda',
      title: 'Agenda Médica',
      subtitle: 'Citas programadas y solicitudes de pacientes',
      actions: [
        IconButton(
          tooltip: 'Escuchar resumen de la agenda',
          onPressed: () {
            final summary = filtered.isEmpty
                ? 'No hay citas en el filtro seleccionado.'
                : 'Tienes ${filtered.length} citas en agenda. Próxima atención: ${filtered.first.patientName} el ${DateFormat('dd/MM/yyyy a las HH:mm').format(filtered.first.scheduledAt)}.';
            SpeechService.instance.speak(summary);
          },
          icon: const Icon(Icons.volume_up_rounded),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () => repo.syncAppointments(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: () => _showScheduleModal(context),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Agendar Control', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () => context.read<GlobalVoiceController>().processSpokenInstruction('¿Qué citas tengo esta semana?'),
                  icon: const Icon(Icons.mic_rounded, color: AppColors.primary),
                  label: const Text('Consultar voz'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip('Todas', 'all'),
                  const SizedBox(width: 8),
                  _filterChip('Hoy', 'today'),
                  const SizedBox(width: 8),
                  _filterChip('Esta semana', 'week'),
                  const SizedBox(width: 8),
                  _filterChip('Solicitudes pacientes', 'requested'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  'No hay citas médicas para el filtro seleccionado.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              ...filtered.map(
                (appt) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.schedule_rounded, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              DateFormat('dd/MM/yyyy • HH:mm').format(appt.scheduledAt),
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: appt.status == 'requested'
                                  ? const Color(0xFFFEF3C7)
                                  : const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              appt.statusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: appt.status == 'requested'
                                    ? const Color(0xFF92400E)
                                    : const Color(0xFF166534),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        appt.patientName,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.heading),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${appt.modality} • ${appt.reason}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => context.go('/patients/${appt.patientId}'),
                            icon: const Icon(Icons.folder_shared_outlined, size: 16),
                            label: const Text('Abrir Ficha', style: TextStyle(fontSize: 12)),
                          ),
                          if (appt.status == 'requested')
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => repo.updateAppointmentStatus(
                                appointmentId: appt.id,
                                status: 'confirmed',
                                channel: 'doctor_mobile_confirmed',
                              ),
                              icon: const Icon(Icons.check_rounded, size: 16),
                              label: const Text('Confirmar Cita', style: TextStyle(fontSize: 12)),
                            ),
                        ],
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

  Widget _filterChip(String label, String value) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }
}
