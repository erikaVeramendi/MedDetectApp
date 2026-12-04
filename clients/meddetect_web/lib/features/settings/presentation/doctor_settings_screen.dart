import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../voice_dictation/presentation/doctor_voice_service.dart';

class DoctorSettingsScreen extends StatefulWidget {
  const DoctorSettingsScreen({super.key});

  @override
  State<DoctorSettingsScreen> createState() => _DoctorSettingsScreenState();
}

class _DoctorSettingsScreenState extends State<DoctorSettingsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool _continuousListening = false;
  bool _readAlertsAutomatically = true;
  String _voiceAccent = 'es-ES';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;
    final voiceService = context.watch<DoctorVoiceService>();

    return AppScaffold(
      currentRoute: '/settings',
      title: 'Perfil y Configuración del Doctor',
      subtitle: 'Credenciales médicas, preferencias del asistente de voz, seguridad y trazabilidad',
      actions: [
        ElevatedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Preferencias médicas actualizadas correctamente.'),
                backgroundColor: AppColors.primary,
              ),
            );
          },
          icon: const Icon(Icons.check, size: 16),
          label: const Text('Guardar Cambios'),
        ),
      ],
      body: Column(
        children: [
          // Sub-navigation tabs
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondaryLight,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              tabs: const [
                Tab(icon: Icon(Icons.badge_outlined, size: 18), text: 'Cuenta Profesional'),
                Tab(icon: Icon(Icons.record_voice_over_rounded, size: 18), text: 'Preferencias de Voz & IA'),
                Tab(icon: Icon(Icons.security_outlined, size: 18), text: 'Seguridad & Accesos'),
              ],
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildProfileTab(user),
                _buildVoicePreferencesTab(voiceService),
                _buildSecurityTab(authProvider),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileTab(dynamic user) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: AppColors.primarySubtle,
                      child: const Icon(Icons.medical_services_rounded, size: 36, color: AppColors.primary),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user?.fullName ?? 'Dra. Camila Valenzuela', style: AppTypography.heading2),
                          const SizedBox(height: 4),
                          Text(
                            'Médico Cirujano • Especialista en Patología y Fisiología Respiratoria',
                            style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Institución: ${user?.institution ?? 'Hospital Clínico Central'}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 20),

                const Text('Credenciales Profesionales Registradas', style: AppTypography.heading3),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: user?.fullName ?? 'Dra. Camila Valenzuela',
                        decoration: const InputDecoration(labelText: 'Nombre Completo Facultativo'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        initialValue: user?.email ?? 'dra.valenzuela@meddetect.org',
                        decoration: const InputDecoration(labelText: 'Correo Institucional'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: user?.medicalLicense ?? 'MED-78421-CH',
                        decoration: const InputDecoration(
                          labelText: 'Número de Registro / Licencia Médica',
                          helperText: 'Estándar para validación de firma digital en atenciones',
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        initialValue: 'Medicina Respiratoria & Triage Clínico',
                        decoration: const InputDecoration(labelText: 'Unidad de Atención / Servicio'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVoicePreferencesTab(DoctorVoiceService service) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.mic, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text('Configuración del Asistente de Voz y Lectura Hablada', style: AppTypography.heading3),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ajuste cómo el asistente interactúa con usted mientras realiza el examen físico o atiende pacientes.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                ),
                const SizedBox(height: 20),

                // Speed Slider
                Text(
                  'Velocidad de Lectura Hablada (TTS): ${service.speechRate.toStringAsFixed(2)}x',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                Slider(
                  value: service.speechRate,
                  min: 0.75,
                  max: 1.5,
                  divisions: 6,
                  label: '${service.speechRate.toStringAsFixed(2)}x',
                  onChanged: (val) => service.setSpeechRate(val),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Text('0.75x (Pausado)', style: TextStyle(fontSize: 11, color: AppColors.textSecondaryLight)),
                    Text('1.0x (Normal)', style: TextStyle(fontSize: 11, color: AppColors.textSecondaryLight)),
                    Text('1.5x (Rápido)', style: TextStyle(fontSize: 11, color: AppColors.textSecondaryLight)),
                  ],
                ),

                const SizedBox(height: 20),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),

                // Accent
                DropdownButtonFormField<String>(
                  initialValue: _voiceAccent,
                  decoration: const InputDecoration(labelText: 'Idioma y Acento de Síntesis'),
                  items: const [
                    DropdownMenuItem(value: 'es-ES', child: Text('Español (Estándar Clínico es-ES)')),
                    DropdownMenuItem(value: 'es-CL', child: Text('Español (Chile es-CL)')),
                    DropdownMenuItem(value: 'es-MX', child: Text('Español (Latinoamérica es-MX)')),
                  ],
                  onChanged: (v) => setState(() => _voiceAccent = v ?? 'es-ES'),
                ),

                const SizedBox(height: 16),

                SwitchListTile(
                  value: _readAlertsAutomatically,
                  onChanged: (v) => setState(() => _readAlertsAutomatically = v),
                  title: const Text('Lectura Hablada Inmediata de Alertas Críticas'),
                  subtitle: const Text('El asistente verbalizará alertas rojas (SatO2 < 90%) en cuanto sean detectadas'),
                ),

                SwitchListTile(
                  value: _continuousListening,
                  onChanged: (v) => setState(() => _continuousListening = v),
                  title: const Text('Modo de Escucha Activa Manos Libres'),
                  subtitle: const Text('Permite activar comandos diciendo "MedDetect" sin presionar el botón'),
                ),

                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () {
                    service.speakText('Prueba de síntesis de voz MedDetect. La velocidad configurada es de ${service.speechRate.toStringAsFixed(2)}.');
                  },
                  icon: const Icon(Icons.volume_up, size: 16),
                  label: const Text('Probar Voz Ahora'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityTab(AuthProvider auth) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Seguridad y Trazabilidad de la Sesión', style: AppTypography.heading3),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.lock_outline, color: AppColors.primary),
                  title: const Text('Contraseña de Acceso Facultativo'),
                  subtitle: const Text('Última actualización hace 45 días'),
                  trailing: OutlinedButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Enlace para actualizar contraseña enviado al correo institucional')),
                      );
                    },
                    child: const Text('Cambiar Contraseña'),
                  ),
                ),
                const Divider(height: 24, color: AppColors.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.devices, color: AppColors.primary),
                  title: const Text('Sesión Activa en este Dispositivo'),
                  subtitle: const Text('Microsoft Edge • Windows x64 • IP: 127.0.0.1 (Estación de Consulta 4)'),
                  trailing: const ClinicalBadge(label: 'ACTIVA', type: ClinicalBadgeType.success),
                ),
                const Divider(height: 24, color: AppColors.border),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    auth.logout();
                    context.go('/login');
                  },
                  icon: const Icon(Icons.logout, size: 16),
                  label: const Text('Cerrar Sesión Segura'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.critical,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
