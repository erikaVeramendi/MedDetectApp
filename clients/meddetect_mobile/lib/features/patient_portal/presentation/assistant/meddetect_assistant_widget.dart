import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'meddetect_assistant_provider.dart';
import '../avatar/pulmi_avatar_widget.dart';
import '../../data/patient_portal_repository.dart';

class MedDetectAssistantWidget extends StatefulWidget {
  const MedDetectAssistantWidget({super.key});

  @override
  State<MedDetectAssistantWidget> createState() => _MedDetectAssistantWidgetState();
}

class _MedDetectAssistantWidgetState extends State<MedDetectAssistantWidget> with TickerProviderStateMixin {
  final TextEditingController _textCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _rotationController.dispose();
    _waveController.dispose();
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendMessage(MedDetectAssistantProvider assistant) {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;
    _textCtrl.clear();

    final portalRepo = context.read<PatientPortalRepository>();

    assistant.sendMessage(
      text,
      onNavigate: (route) {
        context.go(route);
      },
      onDraftSymptom: (data) {
        portalRepo.updateDraft(
          observations: data['observations'] as String?,
          symptoms: data['symptoms'] as List<String>?,
        );
      },
    );
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final assistant = context.watch<MedDetectAssistantProvider>();
    final size = MediaQuery.of(context).size;
    final isMobile = size.width < 600;

    return Stack(
      children: [
        // Conversation Floating Panel (sin botón superpuesto encima)
        if (assistant.isPanelOpen)
          Positioned(
            right: isMobile ? 16 : 24,
            bottom: isMobile ? 16 : 24,
            child: Material(
              color: Colors.transparent,
              elevation: 16,
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                width: isMobile
                    ? size.width - 32
                    : (assistant.isExpanded ? 540 : 410),
                height: isMobile
                    ? (size.height * 0.72)
                    : (assistant.isExpanded ? 640 : 510),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2E4057).withValues(alpha: 0.22),
                      blurRadius: 36,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Column(
                    children: [
                      // Panel Header
                      _buildPanelHeader(context, assistant),

                      // Speech status ticker
                      if (assistant.visualState == AssistantVisualState.speaking && assistant.currentSpokenText.isNotEmpty)
                        _buildSpeakingTicker(assistant),

                      // Messages list
                      Expanded(
                        child: ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          itemCount: assistant.messages.length,
                          itemBuilder: (context, index) {
                            final msg = assistant.messages[index];
                            return _buildMessageItem(context, msg, assistant);
                          },
                        ),
                      ),

                      // Input bar
                      _buildInputFooter(context, assistant),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // Floating Button with Integrated Avatar (solo visible cuando el panel está cerrado)
        if (!assistant.isPanelOpen)
          Positioned(
            right: isMobile ? 16 : 24,
            bottom: isMobile ? 16 : 24,
            child: _buildFloatingButton(context, assistant),
          ),
      ],
    );
  }

  PulmiMood _mapStateToMood(AssistantVisualState state) {
    switch (state) {
      case AssistantVisualState.listening:
        return PulmiMood.listening;
      case AssistantVisualState.processing:
        return PulmiMood.thinking;
      case AssistantVisualState.speaking:
        return PulmiMood.speaking;
      case AssistantVisualState.idle:
      case AssistantVisualState.error:
        return PulmiMood.happy;
    }
  }

  Widget _buildFloatingButton(BuildContext context, MedDetectAssistantProvider assistant) {
    final state = assistant.visualState;
    final mood = _mapStateToMood(state);

    return Semantics(
      label: 'Asistente Pulmi MedDetect. ${state.label}',
      button: true,
      child: InkWell(
        onTap: () {
          assistant.toggleOpen();
          _scrollToBottom();
        },
        borderRadius: BorderRadius.circular(56),
        child: AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            final pulseScale = state == AssistantVisualState.listening
                ? 1.0 + (_pulseController.value * 0.08)
                : (state == AssistantVisualState.speaking ? 1.0 + (_waveController.value * 0.05) : 1.0);

            return Transform.scale(
              scale: pulseScale,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF0F172A),
                      Color(0xFF1E293B),
                      Color(0xFF0D9488),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(56),
                  border: Border.all(
                    color: state.color,
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: state.color.withValues(alpha: 0.42),
                      blurRadius: state == AssistantVisualState.listening ? 22 : 16,
                      spreadRadius: state == AssistantVisualState.listening ? 3 : 1,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 92,
                      height: 92,
                      child: PulmiAvatarWidget(
                        size: 92,
                        mood: mood,
                        interactive: false,
                        showInteractiveHud: false,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Pulmi IA',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: state.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          assistant.isOpen ? 'Minimizar' : state.label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF99F6E4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPanelHeader(BuildContext context, MedDetectAssistantProvider assistant) {
    final state = assistant.visualState;
    final mood = _mapStateToMood(state);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border(bottom: BorderSide(color: Color(0xFF334155))),
      ),
      child: Row(
        children: [
          // Interactive Mini Pulmi Stage inside Assistant Header
          GestureDetector(
            onTap: () {
              assistant.closePanel();
              context.go('/patient/avatar');
            },
            child: SizedBox(
              width: 96,
              height: 96,
              child: PulmiAvatarWidget(
                size: 96,
                mood: mood,
                showInteractiveHud: false,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pulmi — Asistente MedDetect',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: state.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        state.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: state.color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () {
                    assistant.closePanel();
                    context.go('/patient/avatar');
                  },
                  child: const Text(
                    'Abrir Escenario Completo de Pulmi ➔',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF2DD4BF),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Enlarge / Standard button
          IconButton(
            icon: Icon(
              assistant.isExpanded ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
              color: const Color(0xFFCBD5E1),
              size: 20,
            ),
            tooltip: assistant.isExpanded ? 'Reducir tamaño' : 'Ampliar conversación',
            onPressed: assistant.toggleExpanded,
          ),

          // Clear chat
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFFCBD5E1), size: 19),
            tooltip: 'Reiniciar conversación',
            onPressed: assistant.clearConversation,
          ),

          // Close Panel Button
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
            tooltip: 'Cerrar asistente',
            onPressed: assistant.closePanel,
          ),
        ],
      ),
    );
  }

  Widget _buildSpeakingTicker(MedDetectAssistantProvider assistant) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: const Color(0xFFF0FDF4),
      child: Row(
        children: [
          const Icon(Icons.volume_up_rounded, size: 16, color: Color(0xFF15803D)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              assistant.currentSpokenText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF166534), fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageItem(BuildContext context, AssistantMessage msg, MedDetectAssistantProvider assistant) {
    final isUser = msg.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUser) ...[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: msg.isEmergencyAlert ? const Color(0xFFDC2626) : const Color(0xFF0D9488),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    msg.isEmergencyAlert ? Icons.warning_rounded : Icons.smart_toy_rounded,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: isUser
                        ? const Color(0xFF2E4057)
                        : (msg.isEmergencyAlert ? const Color(0xFFFEF2F2) : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isUser ? 16 : 4),
                      bottomRight: Radius.circular(isUser ? 4 : 16),
                    ),
                    border: msg.isEmergencyAlert
                        ? Border.all(color: const Color(0xFFEF4444), width: 1.5)
                        : Border.all(color: isUser ? Colors.transparent : const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    msg.text,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: isUser
                          ? Colors.white
                          : (msg.isEmergencyAlert ? const Color(0xFF991B1B) : const Color(0xFF1E293B)),
                      fontWeight: msg.isEmergencyAlert ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Quick Action chips
          if (!isUser && msg.quickActions != null && msg.quickActions!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: msg.quickActions!.map((action) {
                  return ActionChip(
                    label: Text(
                      action,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF0F766E)),
                    ),
                    backgroundColor: const Color(0xFFCCFBF1),
                    side: const BorderSide(color: Color(0xFF99F6E4)),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    onPressed: () {
                      _textCtrl.text = action;
                      _sendMessage(assistant);
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputFooter(BuildContext context, MedDetectAssistantProvider assistant) {
    final isListening = assistant.visualState == AssistantVisualState.listening;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Microphone button
              Tooltip(
                message: isListening ? 'Detener micrófono' : 'Dictar por voz',
                child: InkWell(
                  onTap: assistant.toggleListening,
                  borderRadius: BorderRadius.circular(24),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isListening ? const Color(0xFFEF4444) : const Color(0xFFCCFBF1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isListening ? Icons.mic_off_rounded : Icons.mic_rounded,
                      color: isListening ? Colors.white : const Color(0xFF0D9488),
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Text Field
              Expanded(
                child: TextField(
                  controller: _textCtrl,
                  decoration: InputDecoration(
                    hintText: isListening ? 'Escuchando tu voz...' : 'Escribe tu consulta...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: const BorderSide(color: Color(0xFF0D9488), width: 1.5),
                    ),
                  ),
                  onSubmitted: (_) => _sendMessage(assistant),
                ),
              ),
              const SizedBox(width: 6),

              // Send button
              IconButton(
                icon: const Icon(Icons.send_rounded, color: Color(0xFF0D9488), size: 20),
                tooltip: 'Enviar mensaje',
                onPressed: () => _sendMessage(assistant),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'MedDetect Resp-IA • La IA no reemplaza la consulta médica presencial',
            style: TextStyle(fontSize: 9.5, color: Color(0xFF94A3B8)),
          ),
        ],
      ),
    );
  }
}
