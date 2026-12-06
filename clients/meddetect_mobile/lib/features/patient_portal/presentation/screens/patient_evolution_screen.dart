import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/local_notification_service.dart';
import '../../../../core/voice/global_voice_controller.dart';
import '../../../../core/widgets/mobile_ui_kit.dart';
import '../../data/patient_portal_repository.dart';
import '../layout/patient_scaffold.dart';

class PatientEvolutionScreen extends StatefulWidget {
  const PatientEvolutionScreen({super.key});

  @override
  State<PatientEvolutionScreen> createState() => _PatientEvolutionScreenState();
}

class _PatientEvolutionScreenState extends State<PatientEvolutionScreen> {
  final List<String> _catalog = const [
    'Tos seca',
    'Tos con flema',
    'Dolor de garganta',
    'Falta de aire',
    'Sibilancias',
    'Fiebre',
    'Opresión en el pecho',
    'Cansancio',
  ];

  final Set<String> _selected = {'Tos seca'};
  double _intensity = 3;
  int _mmrc = 1;
  String _evolution = 'Estable';
  final TextEditingController _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAndSave() async {
    if (_selected.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar registro', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Text(
          'Síntomas: ${_selected.join(", ")}\n'
          'Intensidad: ${_intensity.round()}/10 • Disnea mMRC $_mmrc\n'
          'Evolución: $_evolution\n\n'
          '¿Confirmas guardar este registro en tu historial?',
          style: const TextStyle(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: MobileColors.primary, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _saving = true);
    final repo = context.read<PatientPortalRepository>();
    repo.updateDraft(
      symptoms: _selected.toList(),
      mmrcGrade: _mmrc,
      intensityScore: _intensity.round(),
      perceivedEvolution: _evolution,
      observations: _notesCtrl.text.trim(),
    );
    repo.submitCurrentDraft();
    await repo.syncFromBackend();

    await LocalNotificationService.instance.showNotification(
      idKey: 'sym_saved_${DateTime.now().millisecondsSinceEpoch}',
      title: 'Síntomas registrados en MedDetect',
      body: 'Tu reporte (${_selected.join(", ")}) quedó sincronizado con tu médico tratante.',
    );

    if (mounted) {
      _notesCtrl.clear();
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registro de síntomas guardado y sincronizado.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final logs = repo.symptomLogs;

    return PatientScaffold(
      currentRoute: '/patient/evolution',
      title: 'Síntomas y evolución',
      actions: [
        IconButton(
          tooltip: 'Dictar síntomas por voz',
          icon: const Icon(Icons.mic_none_rounded),
          onPressed: () => context.read<GlobalVoiceController>().processSpokenInstruction('Quiero registrar mis síntomas'),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () => repo.syncFromBackend(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            const SectionTitle(title: 'Nuevo registro'),
            CleanCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '¿Qué síntomas presentas hoy?',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: MobileColors.ink),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _catalog.map((s) {
                      final active = _selected.contains(s);
                      return FilterChip(
                        label: Text(s, style: const TextStyle(fontSize: 12.5)),
                        selected: active,
                        selectedColor: MobileColors.primarySoft,
                        checkmarkColor: MobileColors.primary,
                        onSelected: (v) {
                          setState(() {
                            if (v) {
                              _selected.add(s);
                            } else if (_selected.length > 1) {
                              _selected.remove(s);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Intensidad percibida',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: MobileColors.ink),
                        ),
                      ),
                      Text(
                        '${_intensity.round()} / 10',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: MobileColors.primary),
                      ),
                    ],
                  ),
                  Slider(
                    value: _intensity,
                    min: 1,
                    max: 10,
                    divisions: 9,
                    activeColor: MobileColors.primary,
                    onChanged: (v) => setState(() => _intensity = v),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Falta de aire (escala mMRC)',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: MobileColors.ink),
                        ),
                      ),
                      DropdownButton<int>(
                        value: _mmrc,
                        underline: const SizedBox(),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('0 - Sin ahogo')),
                          DropdownMenuItem(value: 1, child: Text('1 - Al caminar rápido')),
                          DropdownMenuItem(value: 2, child: Text('2 - Paso lento')),
                          DropdownMenuItem(value: 3, child: Text('3 - A los 100 m')),
                          DropdownMenuItem(value: 4, child: Text('4 - En reposo')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _mmrc = v);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Mejor', label: Text('Mejor')),
                      ButtonSegment(value: 'Estable', label: Text('Estable')),
                      ButtonSegment(value: 'Peor', label: Text('Peor')),
                    ],
                    selected: {_evolution},
                    onSelectionChanged: (set) => setState(() => _evolution = set.first),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Observaciones adicionales (opcional)',
                      hintText: 'Ej. Duración en días, uso de inhalador...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _confirmAndSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: MobileColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Guardar registro', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),
            const SectionTitle(title: 'Historial reciente'),
            if (logs.isEmpty)
              const EmptyBox(
                icon: Icons.history_rounded,
                title: 'Sin registros aún',
                subtitle: 'Tus reportes aparecerán aquí y en la ficha de tu médico.',
              )
            else
              ...logs.map(
                (log) => CleanCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              DateFormat('dd/MM/yyyy • HH:mm').format(log.timestamp),
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: MobileColors.ink),
                            ),
                          ),
                          StatusPill(
                            label: '${log.perceivedEvolution} • ${log.intensityScore}/10',
                            color: log.intensityScore >= 7 ? MobileColors.danger : MobileColors.primary,
                            background: log.intensityScore >= 7 ? MobileColors.dangerSoft : MobileColors.primarySoft,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        log.symptoms.join(', '),
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: MobileColors.ink),
                      ),
                      if (log.observations.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          log.observations,
                          style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
