import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/patient_portal_repository.dart';
import '../assistant/meddetect_assistant_provider.dart';
import '../layout/patient_scaffold.dart';

class PatientProfileScreen extends StatefulWidget {
  const PatientProfileScreen({super.key});

  @override
  State<PatientProfileScreen> createState() => _PatientProfileScreenState();
}

class _PatientProfileScreenState extends State<PatientProfileScreen> {
  late TextEditingController _phoneCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _emergNameCtrl;
  late TextEditingController _emergPhoneCtrl;

  @override
  void initState() {
    super.initState();
    final profile = context.read<PatientPortalRepository>().profile;
    _phoneCtrl = TextEditingController(text: profile.phone);
    _emailCtrl = TextEditingController(text: profile.email);
    _addressCtrl = TextEditingController(text: profile.address);
    _emergNameCtrl = TextEditingController(text: profile.emergencyContactName);
    _emergPhoneCtrl = TextEditingController(text: profile.emergencyContactPhone);
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _emergNameCtrl.dispose();
    _emergPhoneCtrl.dispose();
    super.dispose();
  }

  void _saveContactData() {
    final repo = context.read<PatientPortalRepository>();
    final updated = repo.profile.copyWith(
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      emergencyContactName: _emergNameCtrl.text.trim(),
      emergencyContactPhone: _emergPhoneCtrl.text.trim(),
    );
    repo.updateProfile(updated);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF0D9488),
        content: Text('Datos de contacto actualizados correctamente'),
      ),
    );
  }

  void _showCorrectionRequestDialog(BuildContext context) {
    final fieldCtrl = TextEditingController(text: 'Nombre oficial o RUT');
    final reasonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.edit_note_rounded, color: Color(0xFF0D9488)),
            SizedBox(width: 10),
            Text('Solicitud de Rectificación de Datos', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Por normativa de seguridad e integridad del expediente clínico, los datos oficiales de identidad no se modifican directamente desde el portal. Esta solicitud será revisada por el Servicio de Admisión y Registro Clínico.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569), height: 1.35),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: fieldCtrl,
                decoration: const InputDecoration(
                  labelText: 'Dato o campo oficial a rectificar',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motivo y valor correcto deseado',
                  hintText: 'Explica la discrepancia detectada (ej. error en segundo apellido)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: Color(0xFF0D9488),
                  content: Text('Solicitud de rectificación ingresada con N° TCK-RECT-2026-44'),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
            child: const Text('Ingresar Solicitud'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final assistant = context.watch<MedDetectAssistantProvider>();
    final profile = repo.profile;

    return PatientScaffold(
      currentRoute: '/patient/profile',
      title: 'Mi Perfil',
      subtitle: 'Tus datos personales, contacto y preferencias de tu cuenta',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top ID Card
            _buildOfficialIdentityCard(context, profile),

            const SizedBox(height: 24),

            // Contact Data Form Card
            _buildContactDataCard(context, profile),

            const SizedBox(height: 24),

            // Preferences Grid: Notification, Accessibility, Voice
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 880;
                return isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _buildPreferencesCard(context, repo)),
                          const SizedBox(width: 20),
                          Expanded(child: _buildVoiceAccessibilityCard(context, repo, assistant)),
                        ],
                      )
                    : Column(
                        children: [
                          _buildPreferencesCard(context, repo),
                          const SizedBox(height: 20),
                          _buildVoiceAccessibilityCard(context, repo, assistant),
                        ],
                      );
              },
            ),

            const SizedBox(height: 24),

            // Active Sessions Card
            _buildActiveSessionsCard(context, repo),
          ],
        ),
      ),
    );
  }

  Widget _buildOfficialIdentityCard(BuildContext context, dynamic profile) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: const [
                  Icon(Icons.badge_rounded, color: Color(0xFF0D9488), size: 22),
                  SizedBox(width: 10),
                  Text(
                    'Identidad Oficial Vinculada al Expediente',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: () => _showCorrectionRequestDialog(context),
                icon: const Icon(Icons.edit_note_rounded, size: 16),
                label: const Text('Solicitar corrección oficial', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0D9488),
                  side: const BorderSide(color: Color(0xFF0D9488)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 16),
          Wrap(
            spacing: 24,
            runSpacing: 14,
            children: [
              _buildDataPill('Nombre Completo', profile.fullName),
              _buildDataPill('RUT / Identificación', profile.nationalId),
              _buildDataPill('Ficha Clínica (MRN)', profile.medicalRecordNumber),
              _buildDataPill('Fecha de Nacimiento', '${profile.birthDate.day}/${profile.birthDate.month}/${profile.birthDate.year} (${profile.age} años)'),
              _buildDataPill('Sexo Registrado', profile.gender),
              _buildDataPill('Grupo y Factor RH', profile.bloodType),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: const [
                Icon(Icons.lock_outline_rounded, size: 16, color: Color(0xFF64748B)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Protección de identidad: Estos datos provienen del Registro Civil y Admisión Hospitalaria. No son editables libremente.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDataPill(String label, String value) {
    return SizedBox(
      width: 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
        ],
      ),
    );
  }

  Widget _buildContactDataCard(BuildContext context, dynamic profile) {
    return Container(
      padding: const EdgeInsets.all(22),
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
              Row(
                children: const [
                  Icon(Icons.contact_phone_rounded, color: Color(0xFF0D9488), size: 22),
                  SizedBox(width: 10),
                  Text(
                    'Datos de Contacto y Emergencia',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _saveContactData,
                icon: const Icon(Icons.save_rounded, size: 16),
                label: const Text('Guardar cambios'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _phoneCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Teléfono Móvil',
                            prefixIcon: Icon(Icons.phone_android_rounded),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: TextField(
                          controller: _emailCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Correo Electrónico',
                            prefixIcon: Icon(Icons.email_outlined),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _addressCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Dirección Particular',
                      prefixIcon: Icon(Icons.home_outlined),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _emergNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Contacto de Emergencia (Nombre y Parentesco)',
                            prefixIcon: Icon(Icons.people_outline_rounded),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: TextField(
                          controller: _emergPhoneCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Teléfono de Contacto de Emergencia',
                            prefixIcon: Icon(Icons.emergency_rounded),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
        ],
      ),
    );
  }

  Widget _buildPreferencesCard(BuildContext context, PatientPortalRepository repo) {
    final profile = repo.profile;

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
              Icon(Icons.tune_rounded, color: Color(0xFF0D9488), size: 20),
              SizedBox(width: 10),
              Text(
                'Preferencias de Notificación',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SwitchListTile(
            title: const Text('Notificaciones por Correo', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: const Text('Avisos de informes publicados y recordatorios', style: TextStyle(fontSize: 11)),
            value: profile.notifyByEmail,
            activeThumbColor: const Color(0xFF0D9488),
            onChanged: (val) {
              repo.updateProfile(profile.copyWith(notifyByEmail: val));
            },
          ),
          SwitchListTile(
            title: const Text('Notificaciones en el Portal Web', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: const Text('Avisos en la campana de novedades', style: TextStyle(fontSize: 11)),
            value: profile.notifyByPush,
            activeThumbColor: const Color(0xFF0D9488),
            onChanged: (val) {
              repo.updateProfile(profile.copyWith(notifyByPush: val));
            },
          ),
          SwitchListTile(
            title: const Text('Mensajes de Texto (SMS)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: const Text('Alertas críticas y confirmaciones', style: TextStyle(fontSize: 11)),
            value: profile.notifyBySms,
            activeThumbColor: const Color(0xFF0D9488),
            onChanged: (val) {
              repo.updateProfile(profile.copyWith(notifyBySms: val));
            },
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceAccessibilityCard(BuildContext context, PatientPortalRepository repo, MedDetectAssistantProvider assistant) {
    final profile = repo.profile;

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
              Icon(Icons.settings_voice_rounded, color: Color(0xFF0D9488), size: 20),
              SizedBox(width: 10),
              Text(
                'Voz del Asistente y Accesibilidad',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Velocidad de habla del Asistente:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              Text('${assistant.speechRate.toStringAsFixed(1)}x', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0D9488))),
            ],
          ),
          Slider(
            value: assistant.speechRate,
            min: 0.7,
            max: 1.4,
            divisions: 7,
            activeColor: const Color(0xFF0D9488),
            label: '${assistant.speechRate.toStringAsFixed(1)}x',
            onChanged: (val) {
              assistant.setSpeechRate(val);
              repo.updateProfile(profile.copyWith(voiceSpeed: val));
            },
          ),
          SwitchListTile(
            title: const Text('Reducción de movimiento', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: const Text('Minimiza animaciones y transiciones visuales', style: TextStyle(fontSize: 11)),
            value: profile.reducedMotion,
            activeThumbColor: const Color(0xFF0D9488),
            onChanged: (_) => repo.toggleReducedMotion(),
          ),
          SwitchListTile(
            title: const Text('Modo Alto Contraste', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: const Text('Optimizado para baja visión o iluminación fuerte', style: TextStyle(fontSize: 11)),
            value: profile.highContrast,
            activeThumbColor: const Color(0xFF0D9488),
            onChanged: (_) => repo.toggleHighContrast(),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveSessionsCard(BuildContext context, PatientPortalRepository repo) {
    return Container(
      padding: const EdgeInsets.all(22),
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
              Icon(Icons.devices_rounded, color: Color(0xFF0D9488), size: 22),
              SizedBox(width: 10),
              Text(
                'Sesiones Activas y Dispositivos',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...repo.sessions.map((s) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: s.isCurrent ? const Color(0xFFF0FDFA) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: s.isCurrent ? const Color(0xFF99F6E4) : const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Icon(
                    s.device.contains('Smartphone') ? Icons.smartphone_rounded : (s.device.contains('iPad') ? Icons.tablet_rounded : Icons.computer_rounded),
                    color: s.isCurrent ? const Color(0xFF0D9488) : const Color(0xFF64748B),
                    size: 24,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(s.device, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                            if (s.isCurrent) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0D9488),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text('Esta sesión', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text('${s.browser} • IP: ${s.ipAddress}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                      ],
                    ),
                  ),
                  if (!s.isCurrent)
                    TextButton.icon(
                      onPressed: () {
                        repo.terminateSession(s.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Sesión remota finalizada con éxito')),
                        );
                      },
                      icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFDC2626)),
                      label: const Text('Cerrar', style: TextStyle(color: Color(0xFFDC2626), fontSize: 11.5)),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
