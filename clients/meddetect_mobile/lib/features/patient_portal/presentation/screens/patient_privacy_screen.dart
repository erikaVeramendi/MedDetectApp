import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/patient_portal_repository.dart';
import '../layout/patient_scaffold.dart';

class PatientPrivacyScreen extends StatefulWidget {
  const PatientPrivacyScreen({super.key});

  @override
  State<PatientPrivacyScreen> createState() => _PatientPrivacyScreenState();
}

class _PatientPrivacyScreenState extends State<PatientPrivacyScreen> {
  final TextEditingController _currentPassCtrl = TextEditingController();
  final TextEditingController _newPassCtrl = TextEditingController();
  final TextEditingController _confirmPassCtrl = TextEditingController();

  @override
  void dispose() {
    _currentPassCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  void _showChangePasswordDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.password_rounded, color: Color(0xFF0D9488)),
            SizedBox(width: 8),
            Text('Cambiar Contraseña de Acceso', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _currentPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Contraseña Actual', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Nueva Contraseña (mínimo 8 caracteres)', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirmar Nueva Contraseña', border: OutlineInputBorder(), isDense: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: Color(0xFF0D9488),
                  content: Text('Contraseña actualizada exitosamente'),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
            child: const Text('Guardar Contraseña'),
          ),
        ],
      ),
    );
  }

  void _showArcoRightsDialog(BuildContext context) {
    final rightCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.gavel_rounded, color: Color(0xFF0D9488)),
            SizedBox(width: 8),
            Text('Ejercicio de Derechos ARCO', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Puedes ejercer tus derechos de Acceso, Rectificación, Cancelación u Oposición según la normativa de protección de datos de salud (Ley 19.628 / 20.584):',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: rightCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Descripción del requerimiento',
                  hintText: 'Detalla el derecho que deseas ejercer sobre tus registros...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Nota legal: Retirar un consentimiento no borra automáticamente el historial clínico histórico exigido por la ley sanitaria para fines asistenciales.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: Color(0xFF0D9488),
                  content: Text('Solicitud formal de derechos ARCO ingresada N° ARCO-2026-118'),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
            child: const Text('Enviar Solicitud Legal'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final consents = repo.consents;

    return PatientScaffold(
      currentRoute: '/patient/privacy',
      title: 'Privacidad y Seguridad',
      subtitle: 'Tus permisos, consentimientos informados y seguridad de cuenta',
      actions: [
        OutlinedButton.icon(
          onPressed: () => _showChangePasswordDialog(context),
          icon: const Icon(Icons.lock_reset_rounded, size: 16),
          label: const Text('Cambiar contraseña'),
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Consentimientos Informados Registrados
            Container(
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
                      Icon(Icons.fact_check_rounded, color: Color(0xFF0D9488), size: 22),
                      SizedBox(width: 10),
                      Text(
                        'Consentimientos Informados Registrados',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ...consents.map((c) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.isActive ? const Color(0xFFF0FDFA) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.isActive ? const Color(0xFF99F6E4) : const Color(0xFFCBD5E1)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            c.isActive ? Icons.verified_user_rounded : Icons.shield_outlined,
                            color: c.isActive ? const Color(0xFF0D9488) : const Color(0xFF94A3B8),
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        c.title,
                                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                                      ),
                                    ),
                                    Switch(
                                      value: c.isActive,
                                      activeThumbColor: const Color(0xFF0D9488),
                                      onChanged: (_) => repo.toggleConsent(c.id),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  c.description,
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.35),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Versión: ${c.version} • Aceptado el ${c.acceptedDate.day}/${c.acceptedDate.month}/${c.acceptedDate.year}',
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Voice Privacy & Retention Rules
            Container(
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
                      Icon(Icons.mic_none_rounded, color: Color(0xFF0D9488), size: 22),
                      SizedBox(width: 10),
                      Text(
                        'Privacidad de Audio y Asistente de Voz',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '• El micrófono solo se activa cuando tú presionas el botón correspondiente; el sistema no escucha permanentemente en segundo plano.\n• Las transcripciones de voz son procesadas transitoriamente para estructurar borradores.\n• Las grabaciones de audio no se guardan de forma indefinida por defecto en servidores externos.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.5),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ARCO Rights & Legal
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_rounded, color: Color(0xFF2563EB), size: 28),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Tus Derechos sobre tus Datos de Salud (ARCO)', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                        SizedBox(height: 4),
                        Text(
                          'Tienes derecho a solicitar acceso, rectificación, copia o información sobre el tratamiento de tus datos clínicos personales.',
                          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => _showArcoRightsDialog(context),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                    child: const Text('Ejercer Derechos'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
