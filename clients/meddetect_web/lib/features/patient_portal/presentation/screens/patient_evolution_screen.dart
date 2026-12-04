import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/patient_portal_repository.dart';
import '../../domain/patient_portal_models.dart';
import '../assistant/meddetect_assistant_provider.dart';
import '../layout/patient_scaffold.dart';

class PatientEvolutionScreen extends StatefulWidget {
  const PatientEvolutionScreen({super.key});

  @override
  State<PatientEvolutionScreen> createState() => _PatientEvolutionScreenState();
}

class _PatientEvolutionScreenState extends State<PatientEvolutionScreen> {
  final TextEditingController _obsCtrl = TextEditingController();

  final List<String> _availableSymptoms = [
    'Tos seca',
    'Tos con expectoración',
    'Silbido en el pecho (sibilancia)',
    'Falta de aire al caminar',
    'Opresión torácica',
    'Dificultad para dormir',
    'Fatiga o cansancio respiratorio',
    'Resfriado o congestión nasal',
  ];

  @override
  void initState() {
    super.initState();
    final draft = context.read<PatientPortalRepository>().currentDraft;
    _obsCtrl.text = draft.observations;
  }

  @override
  void dispose() {
    _obsCtrl.dispose();
    super.dispose();
  }

  void _confirmAndSubmit(BuildContext context, PatientPortalRepository repo) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.verified_rounded, color: Color(0xFF0D9488)),
            SizedBox(width: 10),
            Text('Confirmar Registro de Evolución', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Revisa el resumen antes de enviar. Una vez confirmado, se incorporará a la bitácora de seguimiento para revisión de la Dra. Camila Valenzuela:',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• Síntomas: ${repo.currentDraft.symptoms.join(", ")}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('• Escala mMRC: ${repo.currentDraft.mmrcDescription}', style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 4),
                    Text('• Intensidad general: ${repo.currentDraft.intensityScore} / 10', style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 4),
                    Text('• Evolución percibida: ${repo.currentDraft.perceivedEvolution}', style: const TextStyle(fontSize: 12)),
                    if (_obsCtrl.text.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('• Observaciones: "${_obsCtrl.text.trim()}"', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Volver a editar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              repo.updateDraft(observations: _obsCtrl.text.trim());
              repo.submitCurrentDraft();
              _obsCtrl.clear();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: Color(0xFF0D9488),
                  content: Text('Registro de síntomas enviado exitosamente al equipo clínico'),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
            child: const Text('Confirmar y Enviar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final assistant = context.watch<MedDetectAssistantProvider>();
    final draft = repo.currentDraft;
    final history = repo.symptomLogs;

    return PatientScaffold(
      currentRoute: '/patient/evolution',
      title: 'Mi Evolución',
      subtitle: 'Registra cómo te sientes hoy para que tu médico pueda hacer seguimiento',
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWideBody = constraints.maxWidth >= 900;
          final isCompact = constraints.maxWidth < 540;
          return SingleChildScrollView(
            padding: EdgeInsets.all(isCompact ? 14 : 24),
            child: isWideBody
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Form Column
                      Expanded(
                        flex: 6,
                        child: _buildFormCard(context, repo, assistant, draft),
                      ),
                      const SizedBox(width: 24),
                      // History & Longitudinal Graph Column
                      Expanded(
                        flex: 5,
                        child: _buildHistoryColumn(context, history),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      _buildFormCard(context, repo, assistant, draft),
                      const SizedBox(height: 24),
                      _buildHistoryColumn(context, history),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _buildFormCard(
    BuildContext context,
    PatientPortalRepository repo,
    MedDetectAssistantProvider assistant,
    PatientSymptomLogItem draft,
  ) {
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
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.edit_note_rounded, color: Color(0xFF0D9488), size: 22),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Nuevo Registro de Síntomas',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Borrador activo', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFFB45309))),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Date & Time
          Text(
            'Fecha y hora: ${draft.timestamp.day}/${draft.timestamp.month}/${draft.timestamp.year} a las ${draft.timestamp.hour}:${draft.timestamp.minute.toString().padLeft(2, "0")} hrs',
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 16),

          // Symptoms selection
          const Text(
            '1. ¿Qué síntomas has presentado hoy o en estos días?',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _availableSymptoms.map((sym) {
              final isSelected = draft.symptoms.contains(sym);
              return FilterChip(
                label: Text(sym, style: TextStyle(fontSize: 12, color: isSelected ? Colors.white : const Color(0xFF334155))),
                selected: isSelected,
                selectedColor: const Color(0xFF0D9488),
                checkmarkColor: Colors.white,
                backgroundColor: const Color(0xFFF1F5F9),
                onSelected: (val) {
                  final list = List<String>.from(draft.symptoms);
                  if (val) {
                    list.add(sym);
                  } else {
                    list.remove(sym);
                  }
                  repo.updateDraft(symptoms: list);
                },
              );
            }).toList(),
          ),

          const SizedBox(height: 20),

          // Validated Scale: mMRC Dyspnea Grade
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              const Text(
                '2. Escala Validada de Disnea (mMRC):',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xFFCCFBF1), borderRadius: BorderRadius.circular(6)),
                child: Text('Grado ${draft.mmrcGrade}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(draft.mmrcDescription, style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
          Slider(
            value: draft.mmrcGrade.toDouble(),
            min: 0,
            max: 4,
            divisions: 4,
            activeColor: const Color(0xFF0D9488),
            label: 'Grado ${draft.mmrcGrade}',
            onChanged: (val) {
              repo.updateDraft(mmrcGrade: val.toInt());
            },
          ),

          const SizedBox(height: 14),

          // Perceived Evolution
          const Text(
            '3. En comparación con la semana anterior, ¿te sientes:',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 8),
          Row(
            children: ['Mejor', 'Igual', 'Peor'].map((opt) {
              final isSel = draft.perceivedEvolution == opt;
              Color chipCol = opt == 'Mejor' ? const Color(0xFF10B981) : (opt == 'Igual' ? const Color(0xFF3B82F6) : const Color(0xFFEF4444));
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    onTap: () => repo.updateDraft(perceivedEvolution: opt),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isSel ? chipCol : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: isSel ? chipCol : const Color(0xFFCBD5E1)),
                      ),
                      child: Text(
                        opt,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isSel ? Colors.white : const Color(0xFF475569)),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),

          // Observations with Voice Dictation
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text(
                '4. Observaciones o detalles:',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              TextButton.icon(
                onPressed: () {
                  assistant.openPanel();
                  assistant.sendMessage('Quiero registrar mis síntomas dictando mis observaciones');
                },
                icon: const Icon(Icons.mic_rounded, size: 16, color: Color(0xFF0D9488)),
                label: const Text('Dictar con Asistente', style: TextStyle(fontSize: 11.5, color: Color(0xFF0D9488))),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _obsCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Ej: Sentí silbido al salir en la mañana con frío; luego cedió tras el inhalador...',
              border: OutlineInputBorder(),
            ),
            onChanged: (text) => repo.updateDraft(observations: text),
          ),

          const SizedBox(height: 20),

          // Action Buttons: Save draft vs Confirm & Submit
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  repo.updateDraft(observations: _obsCtrl.text.trim());
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Borrador guardado localmente')),
                  );
                },
                icon: const Icon(Icons.save_outlined, size: 16),
                label: const Text('Guardar borrador'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _confirmAndSubmit(context, repo),
                icon: const Icon(Icons.send_rounded, size: 16),
                label: const Text('Revisar y Enviar al Médico'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryColumn(BuildContext context, List<PatientSymptomLogItem> history) {
    return Column(
      children: [
        // Longitudinal Evolution Graph
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 6,
                children: [
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.insights_rounded, color: Color(0xFF0D9488), size: 20),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Tendencia Longitudinal de Síntomas',
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(8)),
                    child: const Text('Mejoría (+32%)', style: TextStyle(color: Color(0xFF15803D), fontSize: 10.5, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Visual chart bars dynamically computed from history
              SizedBox(
                height: 110,
                child: Builder(
                  builder: (context) {
                    final recentLogs = history.take(4).toList().reversed.toList();
                    if (recentLogs.isEmpty) {
                      return const Center(
                        child: Text(
                          'Sin registros previos de evolución',
                          style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        ),
                      );
                    }
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: recentLogs.map((log) {
                        final score = log.intensityScore.clamp(1, 10);
                        final barColor = score >= 6
                            ? const Color(0xFFEF4444)
                            : (score >= 4 ? const Color(0xFFF59E0B) : const Color(0xFF0D9488));
                        final dateLbl = '${log.timestamp.day.toString().padLeft(2, "0")}/${log.timestamp.month.toString().padLeft(2, "0")}';
                        return _buildChartBar(dateLbl, score, barColor);
                      }).toList(),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text('Intensidad percibida (Escala 1 al 10 en las últimas 2 semanas)', style: TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8))),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Past Logs List
        Container(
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text('Historial de Registros', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                  ),
                  Text('${history.length} envíos', style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                ],
              ),
              const SizedBox(height: 14),
              ...history.map((log) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            '${log.timestamp.day}/${log.timestamp.month}/${log.timestamp.year}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0D9488)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: log.reviewedByDoctor ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  log.reviewedByDoctor ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
                                  size: 11,
                                  color: log.reviewedByDoctor ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  log.reviewedByDoctor ? 'Revisado por Dra. Valenzuela' : 'Pendiente de revisión',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                    color: log.reviewedByDoctor ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('• Síntomas: ${log.symptoms.join(", ")}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                      Text('• mMRC: Grado ${log.mmrcGrade} | Evolución: ${log.perceivedEvolution}', style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                      if (log.observations.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('"${log.observations}"', style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: Color(0xFF475569))),
                      ],
                      if (log.doctorFeedback != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.forum_outlined, size: 14, color: Color(0xFF16A34A)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Feedback médico: ${log.doctorFeedback}',
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF15803D), fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChartBar(String dayLabel, int score, Color color) {
    final height = (score / 10.0) * 85.0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('$score', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 4),
        Container(
          width: 32,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ),
        const SizedBox(height: 6),
        Text(dayLabel, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
      ],
    );
  }
}
