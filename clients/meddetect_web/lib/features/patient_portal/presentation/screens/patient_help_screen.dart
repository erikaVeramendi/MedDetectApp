import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/patient_portal_repository.dart';
import '../assistant/meddetect_assistant_provider.dart';
import '../layout/patient_scaffold.dart';

class PatientHelpScreen extends StatelessWidget {
  const PatientHelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final assistant = context.watch<MedDetectAssistantProvider>();
    final profile = repo.profile;

    return PatientScaffold(
      currentRoute: '/patient/help',
      title: 'Ayuda y Accesibilidad',
      subtitle: 'Tutoriales, respuestas a dudas frecuentes y opciones de accesibilidad',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Accessibility In-Live Settings Card
            _buildAccessibilityLiveCard(context, repo, profile),

            const SizedBox(height: 24),

            // Clinical Statuses Dictionary Card
            _buildStatusesDictionaryCard(context),

            const SizedBox(height: 24),

            // Voice Assistant Guide Card
            _buildVoiceGuideCard(context, assistant),

            const SizedBox(height: 24),

            // FAQ Accordion
            _buildFaqSection(context),

            const SizedBox(height: 24),

            // Institutional Support Contact
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.support_agent_rounded, color: Color(0xFF0D9488), size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Mesa de Ayuda al Paciente y Soporte Técnico', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                        SizedBox(height: 3),
                        Text(
                          'Horario: Lunes a Viernes 08:00 a 18:00 hrs • Teléfono: +56 2 2999 4400 • Correo: soporte.pacientes@meddetect.org',
                          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccessibilityLiveCard(BuildContext context, PatientPortalRepository repo, dynamic profile) {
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
              Icon(Icons.accessibility_new_rounded, color: Color(0xFF0D9488), size: 22),
              SizedBox(width: 10),
              Text(
                'Herramientas de Accesibilidad e Inclusión Digital',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Escala de tamaño de letra en todo el portal:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text('${(profile.fontSizeScale * 100).toInt()}% del tamaño estándar', style: const TextStyle(fontSize: 12, color: Color(0xFF0D9488), fontWeight: FontWeight.bold)),
                    Slider(
                      value: profile.fontSizeScale,
                      min: 0.9,
                      max: 1.35,
                      divisions: 9,
                      activeColor: const Color(0xFF0D9488),
                      onChanged: (val) => repo.setFontSizeScale(val),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Column(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => repo.toggleHighContrast(),
                    icon: Icon(profile.highContrast ? Icons.check_box : Icons.check_box_outline_blank, color: const Color(0xFF0D9488), size: 18),
                    label: const Text('Modo Alto Contraste'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => repo.toggleReducedMotion(),
                    icon: Icon(profile.reducedMotion ? Icons.check_box : Icons.check_box_outline_blank, color: const Color(0xFF0D9488), size: 18),
                    label: const Text('Reducir animaciones'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusesDictionaryCard(BuildContext context) {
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
              Icon(Icons.menu_book_rounded, color: Color(0xFF0D9488), size: 22),
              SizedBox(width: 10),
              Text(
                'Diccionario de Estados Clínicos (Qué significa cada estado)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildStatusRow(
            title: '1. Solicitado',
            desc: 'Tu médico generó la orden en el sistema. Puedes acudir al servicio para la toma de muestra o toma de imagen.',
            color: const Color(0xFF64748B),
          ),
          const Divider(height: 14),
          _buildStatusRow(
            title: '2. En procesamiento',
            desc: 'La muestra o imagen médica fue capturada y el equipo técnico o laboratorio está procesando los datos.',
            color: const Color(0xFF0284C7),
          ),
          const Divider(height: 14),
          _buildStatusRow(
            title: '3. En revisión médica',
            desc: 'El resultado ya fue obtenido técnicamente y se encuentra en revisión por el facultativo responsable antes de autorizar su publicación.',
            color: const Color(0xFFD97706),
          ),
          const Divider(height: 14),
          _buildStatusRow(
            title: '4. Informe disponible',
            desc: 'El médico autorizó oficialmente la publicación. Ya puedes consultar el informe, ver la imagen y descargar el PDF.',
            color: const Color(0xFF059669),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow({required String title, required String desc, required Color color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(title, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(desc, style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.35)),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceGuideCard(BuildContext context, MedDetectAssistantProvider assistant) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDFA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF99F6E4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.record_voice_over_rounded, color: Color(0xFF0D9488), size: 22),
              SizedBox(width: 10),
              Text(
                'Guía del Asistente MedDetect (Comandos de Voz y Texto)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F766E)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Puedes pulsar el botón flotante en cualquier pantalla y decir o escribir frases cotidianas como:',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF134E4A)),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildCommandChip(assistant, '“Abre mis estudios”'),
              _buildCommandChip(assistant, '“Explícame este informe”'),
              _buildCommandChip(assistant, '“Quiero registrar mis síntomas”'),
              _buildCommandChip(assistant, '“¿Qué significa FEV1?”'),
              _buildCommandChip(assistant, '“¿Tengo documentos nuevos?”'),
              _buildCommandChip(assistant, '“Vuelve al inicio”'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCommandChip(MedDetectAssistantProvider assistant, String cmd) {
    return ActionChip(
      label: Text(cmd, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF0F766E))),
      backgroundColor: Colors.white,
      side: const BorderSide(color: Color(0xFF99F6E4)),
      onPressed: () {
        assistant.openPanel();
        assistant.sendMessage(cmd.replaceAll('“', '').replaceAll('”', ''));
      },
    );
  }

  Widget _buildFaqSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Row(
            children: [
              Icon(Icons.quiz_rounded, color: Color(0xFF0D9488), size: 22),
              SizedBox(width: 10),
              Text('Preguntas Frecuentes (FAQ)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
            ],
          ),
          SizedBox(height: 14),
          ExpansionTile(
            title: Text('¿Por qué no veo un examen si ya me lo realizaron?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  'El sistema protege la seguridad de tu salud. Hasta que el médico o el laboratorio valida técnicamente el resultado y autoriza su publicación, el informe no es visible para evitar interpretaciones prematuras.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
              ),
            ],
          ),
          ExpansionTile(
            title: Text('¿Qué hago si no puedo usar el micrófono?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  'El 100% de las funciones del Asistente MedDetect y de la plataforma están disponibles por escrito mediante el teclado, sin necesidad obligatoria del micrófono.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
              ),
            ],
          ),
          ExpansionTile(
            title: Text('¿El análisis de Inteligencia Artificial es mi diagnóstico final?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  'No. En MedDetect la IA funciona como un soporte explicativo y de asistencia. La máxima autoridad clínica es siempre el médico facultativo tratante que firma tu informe.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
