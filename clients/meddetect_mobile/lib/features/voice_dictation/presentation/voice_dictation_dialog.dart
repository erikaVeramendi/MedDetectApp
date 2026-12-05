import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/speech_service.dart';
import '../domain/voice_models.dart';

class VoiceDictationDialog extends StatefulWidget {
  final Function(VoiceDictationResult)? onApplyData;

  const VoiceDictationDialog({super.key, this.onApplyData});

  @override
  State<VoiceDictationDialog> createState() => _VoiceDictationDialogState();
}

class _VoiceDictationDialogState extends State<VoiceDictationDialog> {
  final SpeechService _speech = SpeechService.instance;
  final ApiClient _apiClient = ApiClient.instance;
  final TextEditingController _transcriptionCtrl = TextEditingController(
    text: 'Paciente de 64 años consulta por tos productiva con esputo verdoso de 5 días de evolución, '
        'disnea de medianos esfuerzos, SatO2 89%, temperatura 38.2 °C, FC 98 lpm y FR 24 rpm. '
        'Al examen físico presenta crepitaciones húmedas en base pulmonar derecha. Antecedente de tabaquismo activo y EPOC.',
  );

  bool _isRecording = false;
  bool _isProcessing = false;
  String _statusMessage = 'Presione el micrófono para dictar en vivo o edite el texto clínico abajo';
  VoiceDictationResult? _result;

  @override
  void initState() {
    super.initState();
    // Estructurar automáticamente el ejemplo inicial para que el doctor vea la extracción de inmediato
    _structureCurrentText();
  }

  @override
  void dispose() {
    if (_isRecording) {
      _speech.stopListening();
    }
    _transcriptionCtrl.dispose();
    super.dispose();
  }

  void _toggleRecording() {
    if (!_isRecording) {
      setState(() {
        _isRecording = true;
        _statusMessage = 'Escuchando micrófono en vivo (Español Médico)... Hable ahora';
      });

      _speech.startListening(
        onResult: (transcript, isFinal) {
          if (!mounted) return;
          setState(() {
            _transcriptionCtrl.text = transcript;
          });
          if (isFinal) {
            _structureCurrentText();
          }
        },
        onError: (err) {
          if (!mounted) return;
          setState(() {
            _isRecording = false;
            _statusMessage = 'Micrófono finalizado ($err). Puede editar el dictado o estructurar directamente.';
          });
          _structureCurrentText();
        },
        onDone: () {
          if (!mounted) return;
          if (_isRecording) {
            setState(() {
              _isRecording = false;
              _statusMessage = 'Captura de voz finalizada. Entidades estructuradas con IA.';
            });
            _structureCurrentText();
          }
        },
      );
    } else {
      _speech.stopListening();
      setState(() {
        _isRecording = false;
        _statusMessage = 'Grabación detenida. Procesando con motor clínico...';
      });
      _structureCurrentText();
    }
  }

  Future<void> _structureCurrentText() async {
    final text = _transcriptionCtrl.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      final response = await _apiClient.post(
        ApiEndpoints.structureClinicalNote,
        body: {'text': text},
      );
      if (mounted && response is Map<String, dynamic>) {
        setState(() {
          _result = VoiceDictationResult.fromBackendJson(response, fallbackRawText: text);
          _isProcessing = false;
        });
        return;
      }
    } catch (_) {
      // Si el microservicio 8002 está apagado, usa el motor NLP local integrado
    }

    if (mounted) {
      setState(() {
        _result = VoiceDictationResult.analyzeLocally(text);
        _isProcessing = false;
      });
    }
  }

  void _applyTemplate(String templateText) {
    _transcriptionCtrl.text = templateText;
    _structureCurrentText();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primarySubtle,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.mic, color: AppColors.primary, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Dictado Clínico Inteligente (Voz + IA)', style: AppTypography.heading3),
                        Text(
                          'Reconocimiento de Voz en Vivo + Estructuración Clínica Ollama (${_result?.engineName ?? "Activo"})',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Recording Area
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: _isRecording ? AppColors.criticalSubtle : AppColors.backgroundLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isRecording ? AppColors.critical : AppColors.borderLight,
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      iconSize: 48,
                      icon: Icon(
                        _isRecording ? Icons.stop_circle : Icons.mic_rounded,
                        color: _isRecording ? AppColors.critical : AppColors.primary,
                      ),
                      onPressed: _isProcessing ? null : _toggleRecording,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _statusMessage,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _isRecording ? AppColors.critical : AppColors.textPrimaryLight,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _buildQuickPresetChip(
                                'Caso NAC + EPOC',
                                'Paciente de 64 años consulta por tos productiva con esputo verdoso de 5 días de evolución, disnea de medianos esfuerzos, SatO2 89%, temperatura 38.2 °C, FC 98 lpm y FR 24 rpm. Crepitaciones húmedas en base pulmonar derecha. Antecedente de tabaquismo y EPOC.',
                              ),
                              _buildQuickPresetChip(
                                'Caso Sospecha TEP',
                                'Paciente de 68 años presenta disnea de reposo súbita de 1 día de evolución y dolor torácico pleurítico izquierdo. SatO2 90%, temperatura 37.1 °C, FC 112 lpm y FR 28 rpm. Taquicárdica con hipoventilación basal izquierda.',
                              ),
                              _buildQuickPresetChip(
                                'Caso Crisis Asmática',
                                'Paciente de 34 años con antecedente de asma bronquial, consulta por tos seca y sibilancias de 2 días de evolución tras exposición a alérgenos. SatO2 96%, temperatura 36.7 °C, FC 84 lpm y FR 20 rpm. Sibilancias espiratorias bilaterales.',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              if (_isProcessing) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(color: AppColors.primary),
              ],

              const SizedBox(height: 16),

              // Editable Transcription Box
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Transcripción Clínica (Editable en vivo):',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimaryLight),
                  ),
                  TextButton.icon(
                    onPressed: _isProcessing ? null : _structureCurrentText,
                    icon: const Icon(Icons.auto_awesome, size: 15),
                    label: const Text('Re-estructurar con IA', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              TextField(
                controller: _transcriptionCtrl,
                maxLines: 3,
                style: const TextStyle(fontSize: 13, height: 1.4),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'Dicte con el micrófono o escriba aquí los hallazgos clínicos...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onChanged: (_) {},
              ),

              // Structured Results View
              if (_result != null) ...[
                const SizedBox(height: 14),
                const Text(
                  'Entidades Clínicas Extraídas (Signos Vitales, Síntomas y Factores de Riesgo):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimaryLight),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _result!.structuredEntities.map((entity) {
                    return Chip(
                      backgroundColor: AppColors.secondarySubtle,
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '${entity.key}: ${entity.value}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondaryDark,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBlue,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.pastelBlue),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Impresión Sugerida: ${_result!.clinicalImpression}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.heading),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Examen Físico: ${_result!.physicalExam}',
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _result == null
                        ? null
                        : () {
                            if (widget.onApplyData != null && _result != null) {
                              widget.onApplyData!(_result!);
                            }
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Dictado estructurado aplicado automáticamente a todos los campos de la consulta'),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                          },
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Aplicar a Ficha Médica'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickPresetChip(String label, String text) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      visualDensity: VisualDensity.compact,
      backgroundColor: Colors.white,
      onPressed: () => _applyTemplate(text),
    );
  }
}
