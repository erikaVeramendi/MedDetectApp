import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../features/auth/presentation/auth_provider.dart';
import 'global_voice_controller.dart';
import 'voice_command_models.dart';

/// Capa Multimodal de Control por Voz Accesible en Toda la Aplicación.
/// Presenta:
/// - Botón flotante grande y accesible de micrófono en las pantallas principales.
/// - Indicador visual claro de estado (Escuchando / Procesando / Hablando / Confirmación).
/// - Texto reconocido editable en tiempo real y alternativa táctil de escritura.
/// - Botones para detener captura, repetir instrucción/respuesta, corregir transcripción y cancelar.
/// - Tarjeta de Confirmación Explícita obligatoria para cualquier operación sensible.
class GlobalVoiceOverlay extends StatefulWidget {
  final Widget child;
  final String currentRoute;

  const GlobalVoiceOverlay({
    super.key,
    required this.child,
    required this.currentRoute,
  });

  @override
  State<GlobalVoiceOverlay> createState() => _GlobalVoiceOverlayState();
}

class _GlobalVoiceOverlayState extends State<GlobalVoiceOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  final TextEditingController _manualOrCorrectionCtrl = TextEditingController();
  final TextEditingController _confirmEditCtrl = TextEditingController();
  String? _boundConfirmationTitle;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant GlobalVoiceOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentRoute != oldWidget.currentRoute) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<GlobalVoiceController>().registerCurrentRoute(widget.currentRoute);
        }
      });
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _manualOrCorrectionCtrl.dispose();
    _confirmEditCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voice = context.watch<GlobalVoiceController>();
    final auth = context.watch<AuthProvider>();

    // Vincular callbacks de GoRouter al controlador transversal
    voice.bindRouter(
      onNavigate: (route) {
        if (mounted) context.go(route);
      },
      canPop: () => mounted && GoRouter.of(context).canPop(),
      onPop: () {
        if (mounted && GoRouter.of(context).canPop()) {
          context.pop();
        }
      },
    );
    voice.registerCurrentRoute(widget.currentRoute);

    if (!auth.isAuthenticated || widget.currentRoute == '/login') {
      return widget.child;
    }

    final isPatient = auth.currentUser?.isPatient ?? false;
    final pending = voice.pendingConfirmation;
    if (pending != null && _boundConfirmationTitle != pending.title) {
      _boundConfirmationTitle = pending.title;
      _confirmEditCtrl.text = pending.initialEditableValue;
    } else if (pending == null) {
      _boundConfirmationTitle = null;
    }

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Stack(
      children: [
        widget.child,

        // Píldora superior de estado activo cuando el panel está contraído
        if (!voice.isSheetExpanded && voice.status != VoiceControlStatus.idle)
          Positioned(
            top: MediaQuery.of(context).padding.top + 60,
            left: 16,
            right: 16,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(16),
              color: const Color(0xFF0F172A),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => voice.toggleSheetExpanded(true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Icon(Icons.graphic_eq_rounded, color: voice.status.accentColor, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          voice.liveTranscript.isNotEmpty
                              ? '"${voice.liveTranscript}"'
                              : voice.status.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          voice.stopCapture(discard: true);
                          voice.stopSpeaking();
                        },
                        child: const Text('Detener', style: TextStyle(color: Color(0xFFFCA5A5), fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // Panel Multimodal Expandible (Inferior, adaptado a una mano en móvil)
        if (voice.isSheetExpanded)
          Positioned(
            left: 10,
            right: 10,
            bottom: bottomInset > 0 ? bottomInset + 8 : 82,
            child: _buildExpandedVoiceSheet(context, voice, isPatient),
          ),

        // Botón Flotante Principal de Micrófono Accesible (>= 56dp)
        if (bottomInset == 0)
          Positioned(
            right: 16,
            bottom: 84,
            child: _buildAccessibleMicFab(context, voice),
          ),
      ],
    );
  }

  Widget _buildAccessibleMicFab(BuildContext context, GlobalVoiceController voice) {
    final isActive = voice.status == VoiceControlStatus.listening ||
        voice.status == VoiceControlStatus.speaking ||
        voice.status == VoiceControlStatus.awaitingConfirmation;

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, _) {
        final extraGlow = isActive ? _pulseController.value * 10 : 2.0;
        return Semantics(
          button: true,
          label: voice.status == VoiceControlStatus.listening
              ? 'Detener micrófono de control por voz'
              : 'Activar control por voz de MedDetect',
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: voice.status.accentColor.withValues(alpha: 0.48),
                  blurRadius: 12 + extraGlow,
                  spreadRadius: isActive ? 2 : 0,
                ),
              ],
            ),
            child: Material(
              color: voice.status.accentColor,
              borderRadius: BorderRadius.circular(32),
              child: InkWell(
                borderRadius: BorderRadius.circular(32),
                onTap: () => voice.toggleMicrophoneCapture(),
                onLongPress: () => voice.toggleSheetExpanded(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        voice.status == VoiceControlStatus.listening
                            ? Icons.stop_circle_outlined
                            : voice.status == VoiceControlStatus.speaking
                                ? Icons.volume_up_rounded
                                : voice.status == VoiceControlStatus.awaitingConfirmation
                                    ? Icons.verified_user_rounded
                                    : Icons.mic_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        voice.status == VoiceControlStatus.listening
                            ? 'Escuchando...'
                            : voice.status == VoiceControlStatus.awaitingConfirmation
                                ? 'Confirmar'
                                : 'Control Voz',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildExpandedVoiceSheet(
    BuildContext context,
    GlobalVoiceController voice,
    bool isPatient,
  ) {
    final maxH = (MediaQuery.of(context).size.height * 0.68).clamp(310.0, 540.0);
    final suggestions = isPatient
        ? const [
            '¿Cuándo es mi próxima cita?',
            'Quiero registrar mis síntomas',
            '¿Tengo notificaciones pendientes?',
            'Mostrar el resultado de mi último estudio',
            'Buscar un centro de salud',
            'Abrir mi historial médico',
          ]
        : const [
            'Busca a Rosa Fuentes',
            '¿Qué citas tengo esta semana?',
            'Muéstrame las alertas pendientes',
            'Agrega una observación a la consulta',
            'Ir a mis pacientes',
            'Abrir la agenda',
          ];

    return Material(
      elevation: 18,
      borderRadius: BorderRadius.circular(22),
      color: Colors.white,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFCBD5E1), width: 1.3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabecera con indicador de estado y controles de voz
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: voice.status.accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isPatient ? 'Control por Voz — Paciente' : 'Control Clínico por Voz — Médico',
                          style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          voice.status.label,
                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: voice.voiceReplyEnabled ? 'Silenciar respuestas habladas' : 'Activar respuestas habladas',
                    onPressed: () => voice.setVoiceReplyEnabled(!voice.voiceReplyEnabled),
                    icon: Icon(
                      voice.voiceReplyEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  if (voice.lastSpokenReply.isNotEmpty)
                    IconButton(
                      tooltip: 'Repetir última respuesta hablada',
                      onPressed: voice.repeatLastReply,
                      icon: const Icon(Icons.replay_rounded, color: Color(0xFF38BDF8), size: 20),
                    ),
                  IconButton(
                    tooltip: 'Minimizar panel de voz',
                    onPressed: () => voice.toggleSheetExpanded(false),
                    icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 24),
                  ),
                ],
              ),
            ),

            // Contenido desplazable: Confirmación pendiente / Transcripción / Historial / Chips
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Mensaje de error comprensible si ocurre
                    if (voice.errorMessage != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                voice.errorMessage!,
                                style: const TextStyle(fontSize: 12.5, color: Color(0xFF991B1B), fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Indicador visible de escucha / procesamiento y texto reconocido en tiempo real
                    if (voice.status == VoiceControlStatus.listening || voice.status == VoiceControlStatus.processing)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDFA),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF5EEAD4)),
                        ),
                        child: Row(
                          children: [
                            if (voice.status == VoiceControlStatus.processing)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2.2),
                              )
                            else
                              const Icon(Icons.mic_rounded, color: Color(0xFFDC2626), size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                voice.liveTranscript.isNotEmpty
                                    ? 'Reconocido: "${voice.liveTranscript}"'
                                    : (voice.status == VoiceControlStatus.processing
                                        ? 'Interpretando intención en español...'
                                        : 'Habla con naturalidad en español...'),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                              ),
                            ),
                            if (voice.status == VoiceControlStatus.listening)
                              TextButton.icon(
                                onPressed: () => voice.stopCapture(discard: true),
                                icon: const Icon(Icons.stop_rounded, size: 16, color: Color(0xFFDC2626)),
                                label: const Text('Detener', style: TextStyle(color: Color(0xFFDC2626), fontSize: 12)),
                              ),
                          ],
                        ),
                      ),

                    // TARJETA DE CONFIRMACIÓN EXPLÍCITA OBLIGATORIA (Seguridad Sección 5)
                    if (voice.pendingConfirmation != null)
                      _buildMandatoryConfirmationCard(context, voice, voice.pendingConfirmation!),

                    // Última transcripción con opción de corregir texto reconocido
                    if (voice.lastRecognizedCommand.isNotEmpty && voice.pendingConfirmation == null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Dijiste: "${voice.lastRecognizedCommand}"',
                                style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), fontStyle: FontStyle.italic),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                _manualOrCorrectionCtrl.text = voice.lastRecognizedCommand;
                              },
                              icon: const Icon(Icons.edit_outlined, size: 15),
                              label: const Text('Corregir', style: TextStyle(fontSize: 11.5)),
                            ),
                          ],
                        ),
                      ),

                    // Última respuesta del sistema
                    if (voice.lastSpokenReply.isNotEmpty && voice.pendingConfirmation == null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F9FF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFBAE6FD)),
                        ),
                        child: Text(
                          voice.lastSpokenReply,
                          style: const TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF0C4A6E), fontWeight: FontWeight.w600),
                        ),
                      ),

                    // Sugerencias táctiles rápidas de comandos naturales
                    const Text(
                      'Comandos sugeridos (puedes hablarlos o tocarlos):',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: suggestions
                          .map(
                            (cmd) => ActionChip(
                              label: Text(cmd, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                              backgroundColor: const Color(0xFFF8FAFC),
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              onPressed: () => voice.processSpokenInstruction(cmd),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),

            const Divider(height: 1, color: Color(0xFFE2E8F0)),

            // Barra inferior: Micrófono + Corrección/Escritura Táctil + Enviar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Row(
                children: [
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: voice.status == VoiceControlStatus.listening
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF0D9488),
                    ),
                    onPressed: voice.toggleMicrophoneCapture,
                    icon: Icon(
                      voice.status == VoiceControlStatus.listening ? Icons.stop_rounded : Icons.mic_rounded,
                      color: Colors.white,
                    ),
                    tooltip: voice.status == VoiceControlStatus.listening ? 'Detener captura' : 'Hablar instrucción',
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _manualOrCorrectionCtrl,
                      textInputAction: TextInputAction.send,
                      decoration: InputDecoration(
                        hintText: 'Escribe o corrige una instrucción...',
                        hintStyle: const TextStyle(fontSize: 12.5),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onSubmitted: (val) {
                        if (val.trim().isNotEmpty) {
                          voice.processSpokenInstruction(val);
                          _manualOrCorrectionCtrl.clear();
                        }
                      },
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      final val = _manualOrCorrectionCtrl.text.trim();
                      if (val.isNotEmpty) {
                        voice.processSpokenInstruction(val);
                        _manualOrCorrectionCtrl.clear();
                      }
                    },
                    icon: const Icon(Icons.send_rounded, color: Color(0xFF0D9488)),
                    tooltip: 'Ejecutar instrucción',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMandatoryConfirmationCard(
    BuildContext context,
    GlobalVoiceController voice,
    PendingVoiceConfirmation pending,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF59E0B), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.shield_rounded, color: Color(0xFFD97706), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  pending.title,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF78350F)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Por seguridad clínica, revisa o corrige los datos antes de confirmar el guardado:',
            style: TextStyle(fontSize: 12, color: Color(0xFF92400E)),
          ),
          const SizedBox(height: 10),
          ...pending.summaryFields.entries.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B)),
                  children: [
                    TextSpan(text: '${e.key}: ', style: const TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: e.value),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _confirmEditCtrl,
            maxLines: 2,
            onChanged: voice.updatePendingEditableValue,
            decoration: const InputDecoration(
              labelText: 'Revisar / corregir texto antes de guardar',
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: voice.cancelPendingAction,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Cancelar'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFDC2626)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: voice.confirmPendingAction,
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: const Text('Confirmar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
