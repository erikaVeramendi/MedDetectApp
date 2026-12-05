import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../auth/presentation/auth_provider.dart';
import 'doctor_voice_service.dart';

class DoctorVoiceOverlay extends StatefulWidget {
  final Widget child;

  const DoctorVoiceOverlay({super.key, required this.child});

  @override
  State<DoctorVoiceOverlay> createState() => _DoctorVoiceOverlayState();
}

class _DoctorVoiceOverlayState extends State<DoctorVoiceOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  final TextEditingController _textInputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _textInputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final voiceService = context.watch<DoctorVoiceService>();
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;
    final roleKey = (user?.isAdmin ?? false)
        ? 'admin'
        : (user?.isLaboratory ?? false)
            ? 'laboratory'
            : 'doctor';
    voiceService.setActiveUserRole(roleKey);

    return Stack(
      children: [
        // Main Screen Content
        widget.child,

        // Omnipresent Floating Voice Assistant Button (Bottom Right)
        Positioned(
          bottom: 24,
          right: 24,
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (context, _) {
              final isInteracting = voiceService.isListening || voiceService.isSpeaking;
              final glow = isInteracting ? _pulseController.value * 8 : 2.0;

              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: voiceService.isSpeaking
                          ? AppColors.aqua.withValues(alpha: 0.6)
                          : voiceService.isListening
                              ? AppColors.critical.withValues(alpha: 0.6)
                              : AppColors.primary.withValues(alpha: 0.35),
                      blurRadius: 12 + glow,
                      spreadRadius: isInteracting ? 2 : 0,
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => voiceService.togglePanel(),
                    borderRadius: BorderRadius.circular(32),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: voiceService.isListening
                              ? [const Color(0xFFD90429), const Color(0xFFEF233C)]
                              : voiceService.isSpeaking
                                  ? [const Color(0xFF00A896), const Color(0xFF028090)]
                                  : [const Color(0xFF2E4057), const Color(0xFF4361EE)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            voiceService.isListening
                                ? Icons.mic
                                : voiceService.isSpeaking
                                    ? Icons.volume_up_rounded
                                    : Icons.record_voice_over_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            voiceService.isListening
                                ? 'Escuchando en continuo...'
                                : voiceService.isSpeaking
                                    ? 'Asistente hablando...'
                                    : 'Asistente de Voz',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Popover Assistant Panel
        if (voiceService.isPanelOpen)
          Positioned(
            bottom: 84,
            right: MediaQuery.of(context).size.width < 520 ? 12 : 24,
            left: MediaQuery.of(context).size.width < 520 ? 12 : null,
            child: _buildVoicePanel(context, voiceService),
          ),
      ],
    );
  }

  Widget _buildVoicePanel(BuildContext context, DoctorVoiceService service) {
    _scrollToBottom();
    final size = MediaQuery.of(context).size;
    final isMobile = size.width < 520;
    final user = context.watch<AuthProvider>().currentUser;
    final isAdmin = user?.isAdmin ?? false;
    final isLab = user?.isLaboratory ?? false;
    final panelTitle = isAdmin
        ? 'Asistente de Voz — Administración'
        : isLab
            ? 'Asistente de Voz — Laboratorio'
            : 'Asistente de Voz — Médico';
    final speakerLabel = user?.fullName ?? 'Dra. Valenzuela';

    return Material(
      elevation: 16,
      borderRadius: BorderRadius.circular(16),
      color: Colors.white,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      child: Container(
        width: isMobile ? size.width - 24 : 440,
        height: isMobile ? (size.height * 0.72).clamp(360.0, 560.0) : 580,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border, width: 1.2),
        ),
        child: Column(
          children: [
            // Panel Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: const BoxDecoration(
                color: Color(0xFF2E4057),
                borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.aqua.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.record_voice_over_rounded, color: AppColors.aqua, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                panelTitle,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: service.isContinuousMode
                                    ? const Color(0xFF10B981).withValues(alpha: 0.25)
                                    : Colors.white24,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: service.isContinuousMode ? const Color(0xFF34D399) : Colors.white38,
                                ),
                              ),
                              child: Text(
                                service.isContinuousMode ? 'MANOS LIBRES ON' : 'PAUSADO',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Text(
                          'Escucha continua activa — hable sin presionar botones',
                          style: TextStyle(
                            color: Color(0xFFC7D6E5),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove, color: Colors.white70, size: 18),
                    tooltip: 'Minimizar ventana (Seguir escuchando)',
                    onPressed: () => service.minimizePanelKeepListening(),
                  ),
                  IconButton(
                    icon: const Icon(Icons.power_settings_new_rounded, color: Color(0xFFFCA5A5), size: 18),
                    tooltip: 'Desactivar asistente de voz',
                    onPressed: () => service.closePanel(),
                  ),
                ],
              ),
            ),

            // Quick Clinical Command Chips adapted to active role (Doctor, Lab, Admin)
            Container(
              color: const Color(0xFFF8FAFC),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: isLab
                      ? [
                          _buildPromptChip(service, '¿Qué solicitudes pendientes tenemos hoy?'),
                          const SizedBox(width: 6),
                          _buildPromptChip(service, '¿Qué estudios esperan validación?'),
                          const SizedBox(width: 6),
                          _buildPromptChip(service, '¿Hay incidencias de laboratorio?'),
                          const SizedBox(width: 6),
                          _buildPromptChip(service, 'Dime toda la información de Rosa Elena'),
                          const SizedBox(width: 6),
                          _buildPromptChip(service, 'Registrar resultado de laboratorio'),
                        ]
                      : isAdmin
                          ? [
                              _buildPromptChip(service, '¿Cómo está la salud del sistema y PostgreSQL?'),
                              const SizedBox(width: 6),
                              _buildPromptChip(service, 'Estado de los modelos de IA'),
                              const SizedBox(width: 6),
                              _buildPromptChip(service, 'Usuarios registrados en base de datos'),
                              const SizedBox(width: 6),
                              _buildPromptChip(service, 'Ver auditoría y seguridad'),
                              const SizedBox(width: 6),
                              _buildPromptChip(service, '¿Qué alertas tengo hoy?'),
                            ]
                          : [
                              _buildPromptChip(service, '¿Qué alertas tengo hoy?'),
                              const SizedBox(width: 6),
                              _buildPromptChip(service, 'Dime toda la información de Rosa Elena'),
                              const SizedBox(width: 6),
                              _buildPromptChip(service, 'Agrega un paciente llamado Juan Pérez de 55 años con EPOC'),
                              const SizedBox(width: 6),
                              _buildPromptChip(service, 'Dime toda la información de Mariana'),
                              const SizedBox(width: 6),
                              _buildPromptChip(service, 'Ver estudios y laboratorios'),
                            ],
                ),
              ),
            ),

            const Divider(height: 1, color: AppColors.border),

            // Conversation Messages Scroll Area
            Expanded(
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: service.messages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final msg = service.messages[index];
                  final isDoc = msg.role == VoiceAssistantRole.doctor;

                  return Align(
                    alignment: isDoc ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 360),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDoc ? AppColors.primary : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(14),
                          topRight: const Radius.circular(14),
                          bottomLeft: Radius.circular(isDoc ? 14 : 2),
                          bottomRight: Radius.circular(isDoc ? 2 : 14),
                        ),
                        border: Border.all(
                          color: isDoc ? AppColors.primaryDark : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isDoc ? Icons.person_outline : Icons.smart_toy_outlined,
                                size: 13,
                                color: isDoc ? Colors.white70 : AppColors.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isDoc ? speakerLabel : 'MedDetect Asistente',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDoc ? Colors.white70 : AppColors.textSecondaryLight,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            msg.text,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: isDoc ? Colors.white : AppColors.heading,
                            ),
                          ),
                          if (!isDoc) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => service.speakText(msg.text),
                                  icon: const Icon(Icons.volume_up, size: 14),
                                  label: const Text('Escuchar de nuevo', style: TextStyle(fontSize: 11)),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: msg.text));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Texto copiado al portapapeles para su uso clínico'),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.copy, size: 14),
                                  label: const Text('Copiar', style: TextStyle(fontSize: 11)),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                                if (msg.targetRoute != null)
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      context.go(msg.targetRoute!);
                                      service.minimizePanelKeepListening();
                                    },
                                    icon: const Icon(Icons.arrow_forward, size: 14),
                                    label: const Text('Abrir módulo', style: TextStyle(fontSize: 11)),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Active Speech or Listening Feedback Indicator
            if (service.isSpeaking || service.isListening)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: service.isListening ? const Color(0xFFFFF1F2) : const Color(0xFFF0FDF4),
                child: Row(
                  children: [
                    Icon(
                      service.isListening ? Icons.mic : Icons.volume_up,
                      color: service.isListening ? AppColors.critical : AppColors.aqua,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        service.isListening
                            ? (service.liveTranscript.isNotEmpty
                                ? 'Escuchando: "${service.liveTranscript}"'
                                : 'Escuchando voz del doctor (Hable ahora)...')
                            : 'Reproduciendo respuesta en voz alta...',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: service.isListening ? AppColors.critical : const Color(0xFF166534),
                        ),
                      ),
                    ),
                    if (service.isSpeaking)
                      TextButton(
                        onPressed: () => service.stopSpeaking(),
                        child: const Text('Pausar voz', style: TextStyle(fontSize: 11)),
                      ),
                  ],
                ),
              ),

            const Divider(height: 1, color: AppColors.border),

            // Bottom Input Controls: Mic Button + Manual Text Input
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.white,
              child: Row(
                children: [
                  // Mic Push-to-Talk / Toggle Button
                  InkWell(
                    onTap: () => service.toggleListening(),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: service.isListening ? AppColors.critical : AppColors.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (service.isListening ? AppColors.critical : AppColors.primary)
                                .withValues(alpha: 0.3),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Icon(
                        service.isListening ? Icons.mic : Icons.mic_none,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Manual Text Alternative Field
                  Expanded(
                    child: TextField(
                      controller: _textInputController,
                      decoration: InputDecoration(
                        hintText: 'Pregunte o dicte aquí...',
                        hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMutedLight),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                      onSubmitted: (value) {
                        if (value.trim().isNotEmpty) {
                          service.processDoctorCommand(value);
                          _textInputController.clear();
                        }
                      },
                    ),
                  ),

                  const SizedBox(width: 8),

                  IconButton(
                    icon: const Icon(Icons.send_rounded, color: AppColors.primary, size: 20),
                    tooltip: 'Enviar orden',
                    onPressed: () {
                      final val = _textInputController.text;
                      if (val.trim().isNotEmpty) {
                        service.processDoctorCommand(val);
                        _textInputController.clear();
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPromptChip(DoctorVoiceService service, String text) {
    return ActionChip(
      label: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      backgroundColor: Colors.white,
      side: const BorderSide(color: AppColors.borderLight),
      onPressed: () => service.processDoctorCommand(text),
    );
  }
}
