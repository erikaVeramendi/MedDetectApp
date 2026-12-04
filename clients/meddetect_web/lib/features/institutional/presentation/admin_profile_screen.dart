import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../auth/presentation/auth_provider.dart';

class AdminProfileScreen extends StatelessWidget {
  const AdminProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;
    final fullName = user?.fullName ?? 'Dr. Roberto Mendoza';
    final email = user?.email ?? 'admin.director@meddetect.org';

    return AppScaffold(
      currentRoute: '/admin/profile',
      title: 'Perfil Administrativo, Seguridad y Comandos de Voz',
      subtitle: 'Gestión de credenciales, sesiones activas y catálogo de comandos de voz supervisados',
      actions: [
        ElevatedButton.icon(
          onPressed: () {
            authProvider.logout();
            context.go('/login');
          },
          icon: const Icon(Icons.logout_rounded, size: 16),
          label: const Text('Cerrar Sesión Segura'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // Security Profile Overview Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: const Color(0xFF7C3AED),
                    child: const Icon(Icons.shield_rounded, color: Colors.white, size: 36),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(fullName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.heading)),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF5F3FF),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFDDD6FE)),
                              ),
                              child: const Text(
                                'Administrador Institucional',
                                style: TextStyle(color: Color(0xFF7C3AED), fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$email • Dirección Médica & Informática Clínica • Hospital Clínico Central',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: const [
                            Icon(Icons.lock_outline, size: 14, color: Color(0xFF16A34A)),
                            SizedBox(width: 4),
                            Text(
                              'Autenticación Multifactor (MFA FIDO2) Activa • Sesión protegida',
                              style: TextStyle(fontSize: 11, color: Color(0xFF16A34A), fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Flujo de cambio de clave iniciado. Verifique el token OTP en su dispositivo de seguridad.'),
                          backgroundColor: Color(0xFF16A34A),
                        ),
                      );
                    },
                    icon: const Icon(Icons.password_rounded, size: 16),
                    label: const Text('Actualizar Contraseña'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // 2 Columns: Active Sessions + Voice Assistant Commands
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Col 1: Active Sessions & Restrictions
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    // Active Sessions Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: const [
                                Text('Sesiones Activas Autorizadas', style: AppTypography.heading3),
                                Text('Máximo 2 simultáneas', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Divider(height: 1, color: AppColors.border),
                            const SizedBox(height: 14),

                            _buildSessionItem(
                              context,
                              device: 'Navegador Web (Edge / Windows 11)',
                              location: 'Santiago, Chile • IP 192.168.10.12 (Red Hospitalaria)',
                              status: 'Esta sesión (Activa ahora)',
                              isCurrent: true,
                            ),
                            const SizedBox(height: 12),
                            _buildSessionItem(
                              context,
                              device: 'Tablet Institucional (iPadOS)',
                              location: 'Santiago, Chile • IP 192.168.10.88 (Pabellón 3)',
                              status: 'Inactiva hace 24 minutos',
                              isCurrent: false,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Admin Security Rules Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Row(
                              children: [
                                Icon(Icons.gavel_rounded, color: AppColors.primary, size: 20),
                                SizedBox(width: 8),
                                Text('Reglas de Seguridad Especial del Administrador', style: AppTypography.heading3),
                              ],
                            ),
                            SizedBox(height: 12),
                            Text(
                              '• No se permite la auto-elevación arbitraria de privilegios.\n'
                              '• Se requiere confirmación obligatoria para suspender otras cuentas administrativas.\n'
                              '• Distinción formal entre credenciales de consola web y secretos de infraestructura (las contraseñas de BD no se usan para iniciar sesión).\n'
                              '• Cada cambio de rol o parámetro crítico queda rubricado en el log inmutable.',
                              style: TextStyle(fontSize: 12, height: 1.6, color: AppColors.heading),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 24),

              // Col 2: Voice Assistant for Admin
              Expanded(
                flex: 3,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDFA),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFF99F6E4)),
                              ),
                              child: const Icon(Icons.mic_rounded, color: Color(0xFF0D9488), size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: const [
                                  Text('Asistente de Voz del Administrador', style: AppTypography.heading3),
                                  Text('Comandos de gestión, supervisión y búsqueda', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'El administrador puede supervisar el estado técnico mediante comandos de voz. Las operaciones destructivas o de elevación de privilegios requieren confirmación manual en pantalla.',
                          style: TextStyle(fontSize: 12, color: AppColors.heading),
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 12),

                        _buildVoiceCommandItem('«Muéstrame las incidencias técnicas abiertas»', 'Abre el panel y filtra tickets no resueltos.'),
                        _buildVoiceCommandItem('«¿Qué servicios están reportando errores?»', 'Consulta las sondas y lee el estado de salud.'),
                        _buildVoiceCommandItem('«Busca la cuenta de Dra. Camila Valenzuela»', 'Abre el directorio y filtra por nombre.'),
                        _buildVoiceCommandItem('«Resume las tareas de procesamiento fallidas»', 'Verifica la cola de inferencia de modelos IA.'),
                        _buildVoiceCommandItem('«Filtra la auditoría por cambios de permisos»', 'Aplica filtro de eventos RBAC en bitácora.'),
                        _buildVoiceCommandItem('«Abre la configuración general»', 'Navega a los parámetros operativos.'),

                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFECACA)),
                          ),
                          child: Row(
                            children: const [
                              Icon(Icons.shield_outlined, size: 16, color: Color(0xFFDC2626)),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Restricción: La voz nunca ejecutará de forma automática borrados masivos, elevación de privilegios ni revelará contraseñas o claves KMS.',
                                  style: TextStyle(fontSize: 11, color: Color(0xFF991B1B), fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSessionItem(
    BuildContext context, {
    required String device,
    required String location,
    required String status,
    required bool isCurrent,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(isCurrent ? Icons.computer_rounded : Icons.tablet_mac_rounded, color: AppColors.primary, size: 22),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(device, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.heading)),
                  const SizedBox(height: 2),
                  Text(location, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(height: 2),
                  Text(status, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isCurrent ? const Color(0xFF16A34A) : AppColors.textSecondary)),
                ],
              ),
            ],
          ),
          if (!isCurrent)
            OutlinedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Sesión secundaria revocada exitosamente.'),
                    backgroundColor: Color(0xFF16A34A),
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                side: const BorderSide(color: Color(0xFFFCA5A5)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
              child: const Text('Revocar Sesión', style: TextStyle(fontSize: 11)),
            ),
        ],
      ),
    );
  }

  Widget _buildVoiceCommandItem(String command, String explanation) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.record_voice_over_rounded, size: 15, color: Color(0xFF0D9488)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(command, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.heading)),
                Text(explanation, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
