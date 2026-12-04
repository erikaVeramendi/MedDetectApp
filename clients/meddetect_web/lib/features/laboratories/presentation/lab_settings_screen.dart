import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../auth/presentation/auth_provider.dart';

class LabSettingsScreen extends StatefulWidget {
  const LabSettingsScreen({super.key});

  @override
  State<LabSettingsScreen> createState() => _LabSettingsScreenState();
}

class _LabSettingsScreenState extends State<LabSettingsScreen> {
  bool _notifyNewRequests = true;
  bool _notifyDelays = true;
  bool _notifyDevolutions = true;
  bool _voiceAssistantAudioFeedback = true;
  String _dateFormat = 'DD/MM/YYYY (Chile / ISO)';

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;

    return AppScaffold(
      currentRoute: '/lab/settings',
      title: 'Perfil y Configuración de Laboratorio',
      subtitle: 'Credenciales técnicas, preferencias operativas, seguridad y control del asistente de voz',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // User Profile Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: AppColors.surfaceBlue,
                    child: const Icon(Icons.biotech_rounded, size: 40, color: AppColors.primary),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              user?.fullName ?? 'Tec. Manuel González',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.heading),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'CUENTA ACTIVA & AUDITADA',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF166534)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Cargo: Tecnólogo Médico • Licencia LAB-44120-CH',
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Institución: Laboratorio Clínico & Bioquímica Central • ID: usr_lab_003',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Correo autorizado: ${user?.email ?? "tm.gonzalez@meddetect.org"}',
                          style: const TextStyle(fontSize: 12, color: AppColors.primary),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      authProvider.logout();
                      context.go('/login');
                    },
                    icon: const Icon(Icons.logout_rounded, size: 16),
                    label: const Text('Cerrar Sesión'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFDC2626)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Voice Assistant Settings for Laboratory
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.mic_rounded, color: AppColors.primary, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Asistente de Voz para Personal de Laboratorio',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.heading),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'El asistente de voz transversal permite buscar solicitudes, dictar observaciones técnicas en borradores y consultar estados sin desviar la vista del instrumental.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Comandos de voz autorizados para el rol de laboratorio:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        SizedBox(height: 6),
                        Text('• «Muéstrame las solicitudes pendientes» ➔ Navega a bandeja de solicitudes.', style: TextStyle(fontSize: 11.5)),
                        Text('• «¿Qué resultados faltan validar?» ➔ Abre revisión y control de calidad.', style: TextStyle(fontSize: 11.5)),
                        Text('• «Muéstrame las incidencias abiertas» ➔ Abre panel operativo de incidencias.', style: TextStyle(fontSize: 11.5)),
                        Text('• «Dicta esta observación en el borrador» ➔ Transcribe notas técnicas con confirmación visual.', style: TextStyle(fontSize: 11.5)),
                        Text('• «Guarda el registro como borrador» ➔ Persiste datos sin publicar.', style: TextStyle(fontSize: 11.5)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    title: const Text('Confirmación auditiva y síntesis de voz (TTS)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Lee en voz alta confirmaciones y avisos de nuevas solicitudes prioritarias.', style: TextStyle(fontSize: 11.5)),
                    value: _voiceAssistantAudioFeedback,
                    activeThumbColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (v) => setState(() => _voiceAssistantAudioFeedback = v),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Operational Notifications & Format Settings
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Preferencias Operativas y Notificaciones',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.heading),
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    title: const Text('Notificar nuevas solicitudes médicas recibidas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Aviso inmediato cuando un médico emita una solicitud urgente o rutinaria.', style: TextStyle(fontSize: 11.5)),
                    value: _notifyNewRequests,
                    activeThumbColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (v) => setState(() => _notifyNewRequests = v),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  SwitchListTile(
                    title: const Text('Alertas de retraso según plazos configurados (SLA)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Alerta visual cuando un estudio de urgencia supere 45 minutos sin procesar.', style: TextStyle(fontSize: 11.5)),
                    value: _notifyDelays,
                    activeThumbColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (v) => setState(() => _notifyDelays = v),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  SwitchListTile(
                    title: const Text('Avisos de devolución de estudios para corrección', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Recibir notificación si el responsable de calidad devuelve un borrador observado.', style: TextStyle(fontSize: 11.5)),
                    value: _notifyDevolutions,
                    activeThumbColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (v) => setState(() => _notifyDevolutions = v),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Text('Formato de fecha y huso horario institucional:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 14),
                      DropdownButton<String>(
                        value: _dateFormat,
                        underline: const SizedBox(),
                        items: const [
                          DropdownMenuItem(value: 'DD/MM/YYYY (Chile / ISO)', child: Text('DD/MM/YYYY (Chile / ISO)')),
                          DropdownMenuItem(value: 'YYYY-MM-DD (Estándar HL7)', child: Text('YYYY-MM-DD (Estándar HL7)')),
                        ],
                        onChanged: (v) => setState(() => _dateFormat = v ?? _dateFormat),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Security & Policy Guarantees
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'Políticas de Seguridad y Límites del Rol',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.heading),
                  ),
                  SizedBox(height: 8),
                  Text('• No elevación arbitraria: El personal de laboratorio no puede asignarse permisos administrativos ni de médico.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  SizedBox(height: 4),
                  Text('• Principio de mínimo privilegio: La consulta de pacientes y documentos está restringida a los estudios asignados.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  SizedBox(height: 4),
                  Text('• Trazabilidad inmutable: Todas las cargas, validaciones y rectificaciones quedan registradas en el log de auditoría.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  SizedBox(height: 4),
                  Text('• Seguridad en voz: Las acciones de voz nunca publican automáticamente resultados validados ni modifican diagnósticos médicos.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
