import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../features/auth/presentation/auth_provider.dart';
import '../widgets/mobile_ui_kit.dart';
import 'global_voice_controller.dart';
import 'voice_command_models.dart';

/// Capa de Control por Voz limpia y no invasiva para toda la aplicación.
/// El micrófono se activa explícitamente (botón flotante discreto o ícono en AppBar),
/// presenta transcripción editable en español y exige confirmación antes de guardar.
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

class _GlobalVoiceOverlayState extends State<GlobalVoiceOverlay> {
  final TextEditingController _manualOrCorrectionCtrl = TextEditingController();
  final TextEditingController _confirmEditCtrl = TextEditingController();
  String? _boundConfirmationTitle;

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
    _manualOrCorrectionCtrl.dispose();
    _confirmEditCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voice = context.watch<GlobalVoiceController>();
    final auth = context.watch<AuthProvider>();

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

        if (voice.isSheetExpanded)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => voice.toggleSheetExpanded(false),
              child: Container(color: Colors.black.withValues(alpha: 0.28)),
            ),
          ),

        if (voice.isSheetExpanded)
          Positioned(
            left: 12,
            right: 12,
            bottom: bottomInset > 0 ? bottomInset + 8 : 16,
            child: _buildCleanVoiceSheet(context, voice, isPatient),
          ),

        if (!voice.isSheetExpanded && bottomInset == 0)
          Positioned(
            right: 16,
            bottom: 78,
            child: Semantics(
              button: true,
              label: 'Activar control por voz',
              child: FloatingActionButton(
                heroTag: 'meddetect_global_voice_fab',
                elevation: 3,
                backgroundColor: voice.status == VoiceControlStatus.listening
                    ? MobileColors.danger
                    : voice.status == VoiceControlStatus.awaitingConfirmation
                        ? MobileColors.warning
                        : MobileColors.primary,
                foregroundColor: Colors.white,
                onPressed: () => voice.toggleMicrophoneCapture(),
                child: Icon(
                  voice.status == VoiceControlStatus.listening
                      ? Icons.stop_rounded
                      : voice.status == VoiceControlStatus.speaking
                          ? Icons.volume_up_rounded
                          : Icons.mic_rounded,
                  size: 24,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCleanVoiceSheet(
    BuildContext context,
    GlobalVoiceController voice,
    bool isPatient,
  ) {
    final maxH = (MediaQuery.of(context).size.height * 0.64).clamp(300.0, 520.0);
    final suggestions = isPatient
        ? const [
            '¿Cuándo es mi próxima cita?',
            'Quiero registrar mis síntomas',
            '¿Tengo notificaciones pendientes?',
            'Mostrar mi último estudio',
          ]
        : const [
            'Busca a Rosa Fuentes',
            '¿Qué citas tengo esta semana?',
            'Muéstrame las alertas pendientes',
            'Agrega una observación a la consulta',
          ];

    return Material(
      elevation: 10,
      borderRadius: BorderRadius.circular(18),
      color: MobileColors.surface,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: MobileColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabecera sobria
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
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
                        const Text(
                          'Control por voz',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: MobileColors.ink,
                          ),
                        ),
                        Text(
                          voice.status.label,
                          style: const TextStyle(fontSize: 12, color: MobileColors.inkSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: voice.voiceReplyEnabled ? 'Silenciar voz' : 'Activar voz',
                    onPressed: () => voice.setVoiceReplyEnabled(!voice.voiceReplyEnabled),
                    icon: Icon(
                      voice.voiceReplyEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                      size: 20,
                      color: MobileColors.inkSecondary,
                    ),
                  ),
                  if (voice.lastSpokenReply.isNotEmpty)
                    IconButton(
                      tooltip: 'Repetir respuesta',
                      onPressed: voice.repeatLastReply,
                      icon: const Icon(Icons.replay_rounded, size: 20, color: MobileColors.primary),
                    ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => voice.toggleSheetExpanded(false),
                    icon: const Icon(Icons.close_rounded, size: 22, color: MobileColors.inkSecondary),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: MobileColors.border),

            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (voice.errorMessage != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: MobileColors.dangerSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          voice.errorMessage!,
                          style: const TextStyle(fontSize: 12.5, color: MobileColors.danger),
                        ),
                      ),

                    if (voice.status == VoiceControlStatus.listening ||
                        voice.status == VoiceControlStatus.processing)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: MobileColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            if (voice.status == VoiceControlStatus.processing)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            else
                              const Icon(Icons.mic_rounded, color: MobileColors.danger, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                voice.liveTranscript.isNotEmpty
                                    ? voice.liveTranscript
                                    : (voice.status == VoiceControlStatus.processing
                                        ? 'Procesando instrucción...'
                                        : 'Escuchando en español...'),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: MobileColors.ink,
                                ),
                              ),
                            ),
                            if (voice.status == VoiceControlStatus.listening)
                              TextButton(
                                onPressed: () => voice.stopCapture(discard: true),
                                child: const Text('Detener', style: TextStyle(color: MobileColors.danger)),
                              ),
                          ],
                        ),
                      ),

                    if (voice.pendingConfirmation != null)
                      _buildConfirmationCard(voice, voice.pendingConfirmation!),

                    if (voice.lastRecognizedCommand.isNotEmpty && voice.pendingConfirmation == null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Instrucción: "${voice.lastRecognizedCommand}"',
                                style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                _manualOrCorrectionCtrl.text = voice.lastRecognizedCommand;
                              },
                              child: const Text('Corregir', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ),

                    if (voice.lastSpokenReply.isNotEmpty && voice.pendingConfirmation == null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: MobileColors.canvas,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: MobileColors.border),
                        ),
                        child: Text(
                          voice.lastSpokenReply,
                          style: const TextStyle(fontSize: 13.5, height: 1.4, color: MobileColors.ink),
                        ),
                      ),

                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: suggestions
                          .map(
                            (cmd) => ActionChip(
                              label: Text(cmd, style: const TextStyle(fontSize: 12)),
                              backgroundColor: MobileColors.canvas,
                              side: const BorderSide(color: MobileColors.border),
                              onPressed: () => voice.processSpokenInstruction(cmd),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),

            const Divider(height: 1, color: MobileColors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Row(
                children: [
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: voice.status == VoiceControlStatus.listening
                          ? MobileColors.danger
                          : MobileColors.primary,
                    ),
                    onPressed: voice.toggleMicrophoneCapture,
                    icon: Icon(
                      voice.status == VoiceControlStatus.listening ? Icons.stop_rounded : Icons.mic_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _manualOrCorrectionCtrl,
                      textInputAction: TextInputAction.send,
                      decoration: InputDecoration(
                        hintText: 'Escribir o corregir comando...',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                    icon: const Icon(Icons.send_rounded, color: MobileColors.primary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmationCard(GlobalVoiceController voice, PendingVoiceConfirmation pending) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MobileColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCD34D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            pending.title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: MobileColors.ink),
          ),
          const SizedBox(height: 6),
          ...pending.summaryFields.entries.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                '${e.key}: ${e.value}',
                style: const TextStyle(fontSize: 12.5, color: MobileColors.ink),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _confirmEditCtrl,
            maxLines: 2,
            onChanged: voice.updatePendingEditableValue,
            decoration: const InputDecoration(
              labelText: 'Revisar o editar antes de guardar',
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: voice.cancelPendingAction,
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MobileColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: voice.confirmPendingAction,
                  child: const Text('Confirmar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
