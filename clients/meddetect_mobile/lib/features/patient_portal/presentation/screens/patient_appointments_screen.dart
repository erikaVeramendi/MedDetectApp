import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/speech_service.dart';
import '../../../../core/voice/global_voice_controller.dart';
import '../../../appointments/data/appointments_repository.dart';
import '../../../auth/presentation/auth_provider.dart';
import '../layout/patient_scaffold.dart';

class PatientAppointmentsScreen extends StatefulWidget {
  const PatientAppointmentsScreen({super.key});

  @override
  State<PatientAppointmentsScreen> createState() => _PatientAppointmentsScreenState();
}

class _PatientAppointmentsScreenState extends State<PatientAppointmentsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pid = context.read<AuthProvider>().currentUser?.effectivePatientId ?? 'pat_004';
      context.read<AppointmentsRepository>().syncAppointments(patientId: pid);
    });
  }

  Future<void> _showRequestAppointmentSheet(BuildContext context, String patientId, String patientName) async {
    final reasonCtrl = TextEditingController();
    String modality = 'Presencial';
    DateTime selectedDate = DateTime.now().add(const Duration(days: 3));
    TimeOfDay selectedTime = const TimeOfDay(hour: 10, minute: 30);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Solicitar Cita Médica Respiratoria',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 6),
                const Text(
                  'También puedes solicitarla por voz diciendo: "Quiero solicitar una cita".',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Motivo de la consulta',
                    hintText: 'Ej. Control de asma e inhalador, tos persistente...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: modality,
                  decoration: const InputDecoration(
                    labelText: 'Modalidad preferida',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Presencial', child: Text('Presencial en Policlínico')),
                    DropdownMenuItem(value: 'Telemedicina', child: Text('Control por Telemedicina')),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheetState(() => modality = v);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 120)),
                          );
                          if (picked != null) {
                            setSheetState(() => selectedDate = picked);
                          }
                        },
                        icon: const Icon(Icons.calendar_today_rounded, size: 16),
                        label: Text(DateFormat('dd/MM/yyyy').format(selectedDate)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(context: ctx, initialTime: selectedTime);
                          if (t != null) {
                            setSheetState(() => selectedTime = t);
                          }
                        },
                        icon: const Icon(Icons.access_time_rounded, size: 16),
                        label: Text(selectedTime.format(ctx)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () async {
                    final reason = reasonCtrl.text.trim();
                    if (reason.isEmpty) return;
                    final dt = DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedTime.hour,
                      selectedTime.minute,
                    );
                    Navigator.pop(ctx);
                    final confirmed = await _confirmDialog(
                      context,
                      title: 'Confirmar Solicitud de Cita',
                      message:
                          '¿Deseas enviar la solicitud de cita $modality para el ${DateFormat('dd/MM/yyyy HH:mm').format(dt)} por "$reason"?',
                    );
                    if (confirmed && context.mounted) {
                      await context.read<AppointmentsRepository>().createAppointment(
                            patientId: patientId,
                            patientName: patientName,
                            scheduledAt: dt,
                            reason: reason,
                            modality: modality,
                            channel: 'mobile_touch_confirmed',
                          );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: Color(0xFF0D9488),
                            content: Text('Solicitud de cita registrada en MedDetect.'),
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('Revisar y Solicitar Cita', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<bool> _confirmDialog(BuildContext context, {required String title, required String message}) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text(message, style: const TextStyle(fontSize: 13.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    final pid = user?.effectivePatientId ?? 'pat_004';
    final pname = user?.fullName ?? 'Paciente MedDetect';
    final apptsRepo = context.watch<AppointmentsRepository>();
    final myAppointments = apptsRepo.forPatient(pid);
    final nextAppt = apptsRepo.nextAppointmentForPatient(pid);

    return PatientScaffold(
      currentRoute: '/patient/appointments',
      title: 'Mis Citas',
      subtitle: 'Consulta tu próxima atención o solicita una nueva cita',
      body: RefreshIndicator(
        onRefresh: () => apptsRepo.syncAppointments(patientId: pid),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Botón principal accesible para solicitar cita táctil o por voz
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => _showRequestAppointmentSheet(context, pid, pname),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    label: const Text('Solicitar Cita', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => context.read<GlobalVoiceController>().processSpokenInstruction('Quiero solicitar una cita'),
                  icon: const Icon(Icons.mic_rounded, color: Color(0xFF0D9488)),
                  label: const Text('Por voz'),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Tarjeta destacada: Próxima Cita
            if (nextAppt != null) ...[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F766E), Color(0xFF0284C7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'PRÓXIMA CITA • ${nextAppt.statusLabel.toUpperCase()}',
                            style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Escuchar detalles de mi próxima cita',
                          onPressed: () {
                            SpeechService.instance.speakAvatar(
                              'Tu próxima cita es el ${DateFormat('dd/MM/yyyy a las HH:mm').format(nextAppt.scheduledAt)} '
                              'con ${nextAppt.doctorName} en ${nextAppt.institution}. Motivo: ${nextAppt.reason}.',
                            );
                          },
                          icon: const Icon(Icons.volume_up_rounded, color: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      DateFormat('EEEE dd/MM/yyyy • HH:mm', 'es').format(nextAppt.scheduledAt),
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${nextAppt.doctorName} — ${nextAppt.specialty}',
                      style: const TextStyle(color: Color(0xFFE0F2FE), fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${nextAppt.institution} (${nextAppt.modality})',
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Motivo: ${nextAppt.reason}',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            const Text(
              'Todas tus citas registradas',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
            ),
            const SizedBox(height: 10),

            if (myAppointments.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'Aún no tienes citas médicas registradas. Toca "Solicitar Cita" o pídelo por voz.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              )
            else
              ...myAppointments.map((appt) {
                final isCancelled = appt.isCancelled;
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isCancelled ? const Color(0xFFFECACA) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.event_available_rounded,
                            color: isCancelled ? const Color(0xFFDC2626) : const Color(0xFF0D9488),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              DateFormat('dd/MM/yyyy • HH:mm').format(appt.scheduledAt),
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isCancelled ? const Color(0xFFFEF2F2) : const Color(0xFFF0FDFA),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              appt.statusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isCancelled ? const Color(0xFFDC2626) : const Color(0xFF0F766E),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${appt.doctorName} • ${appt.modality}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        appt.reason,
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
                      ),
                      if (!isCancelled) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () async {
                              final ok = await _confirmDialog(
                                context,
                                title: 'Confirmar Cancelación de Cita',
                                message:
                                    '¿Estás seguro de que deseas cancelar tu cita del ${DateFormat('dd/MM/yyyy HH:mm').format(appt.scheduledAt)}?',
                              );
                              if (ok && context.mounted) {
                                await apptsRepo.updateAppointmentStatus(
                                  appointmentId: appt.id,
                                  status: 'cancelled',
                                  channel: 'mobile_touch_confirmed',
                                );
                              }
                            },
                            icon: const Icon(Icons.cancel_outlined, size: 16, color: Color(0xFFDC2626)),
                            label: const Text('Cancelar cita', style: TextStyle(color: Color(0xFFDC2626), fontSize: 12)),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
