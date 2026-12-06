import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/services/speech_service.dart';
import '../../../../core/widgets/mobile_ui_kit.dart';
import '../../data/patient_portal_repository.dart';
import '../../domain/patient_portal_models.dart';
import '../layout/patient_scaffold.dart';

class PatientStudiesScreen extends StatefulWidget {
  const PatientStudiesScreen({super.key});

  @override
  State<PatientStudiesScreen> createState() => _PatientStudiesScreenState();
}

class _PatientStudiesScreenState extends State<PatientStudiesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PatientPortalRepository>().syncFromBackend();
    });
  }

  void _openStudyDetail(BuildContext context, PatientStudyItem study) {
    bool showHeatmap = false;
    final imgUrl = ApiEndpoints.resolveMediaUrl(study.imageUrl);
    final gradUrl = ApiEndpoints.resolveMediaUrl(study.gradCamUrl);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MobileColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(18),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      study.title,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: MobileColors.ink),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Escuchar informe en voz alta',
                    onPressed: () {
                      final text = study.medicalReport ??
                          study.aiSimpleLanguageExplanation ??
                          study.aiFindings ??
                          'Este estudio se encuentra en revisión por tu médico tratante.';
                      SpeechService.instance.speakAvatar('${study.title}. $text');
                    },
                    icon: const Icon(Icons.volume_up_outlined, color: MobileColors.primary),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(
                '${study.modality} • ${DateFormat('dd/MM/yyyy').format(study.performedDate ?? study.requestedDate)}',
                style: const TextStyle(fontSize: 12.5, color: MobileColors.inkSecondary),
              ),
              const SizedBox(height: 14),

              if (imgUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    height: 270,
                    color: const Color(0xFF0B131E),
                    child: InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 4.0,
                      child: Image.network(
                        showHeatmap && gradUrl.isNotEmpty ? gradUrl : imgUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Center(
                          child: Text(
                            'Imagen no disponible en este momento',
                            style: TextStyle(color: Colors.white70, fontSize: 12.5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (gradUrl.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mostrar mapa de calor IA (Grad-CAM)', style: TextStyle(fontSize: 13.5)),
                    value: showHeatmap,
                    activeTrackColor: MobileColors.primary,
                    onChanged: (v) => setSheetState(() => showHeatmap = v),
                  ),
                ],
                const SizedBox(height: 12),
              ],

              if (study.medicalReport != null && study.medicalReport!.trim().isNotEmpty) ...[
                const Text(
                  'Informe médico validado',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: MobileColors.ink),
                ),
                const SizedBox(height: 6),
                CleanCard(
                  color: MobileColors.canvas,
                  child: Text(
                    study.medicalReport!,
                    style: const TextStyle(fontSize: 13.5, height: 1.45, color: MobileColors.ink),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              if (study.aiFindings != null && study.aiFindings!.trim().isNotEmpty) ...[
                const Text(
                  'Resumen de análisis de apoyo',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: MobileColors.ink),
                ),
                const SizedBox(height: 6),
                CleanCard(
                  color: MobileColors.primarySoft,
                  borderColor: Colors.transparent,
                  child: Text(
                    study.aiSimpleLanguageExplanation ?? study.aiFindings!,
                    style: const TextStyle(fontSize: 13, height: 1.45, color: MobileColors.ink),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final studies = repo.studies;
    final docs = repo.documents;

    return PatientScaffold(
      currentRoute: '/patient/studies',
      title: 'Estudios e informes',
      body: RefreshIndicator(
        onRefresh: () => repo.syncFromBackend(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            const SectionTitle(title: 'Exámenes publicados'),
            if (studies.isEmpty)
              const EmptyBox(
                icon: Icons.description_outlined,
                title: 'Sin estudios publicados',
                subtitle: 'Cuando tu médico valide un examen, aparecerá disponible aquí.',
              )
            else
              ...studies.map((s) {
                final available = s.status == StudyStatus.informeDisponible;
                return CleanCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  onTap: () => _openStudyDetail(context, s),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: available ? MobileColors.primarySoft : MobileColors.warningSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.biotech_outlined,
                          color: available ? MobileColors.primary : MobileColors.warning,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: MobileColors.ink),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${s.modality} • ${DateFormat('dd/MM/yyyy').format(s.performedDate ?? s.requestedDate)}',
                              style: const TextStyle(fontSize: 12, color: MobileColors.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: available ? 'Listo' : 'En revisión',
                        color: available ? MobileColors.success : MobileColors.warning,
                        background: available ? MobileColors.successSoft : MobileColors.warningSoft,
                      ),
                    ],
                  ),
                );
              }),

            if (docs.isNotEmpty) ...[
              const SizedBox(height: 18),
              const SectionTitle(title: 'Documentos clínicos'),
              ...docs.take(5).map(
                (d) => CleanCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.picture_as_pdf_outlined, color: MobileColors.navy, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: MobileColors.ink),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${d.fileType} • ${DateFormat('dd/MM/yyyy').format(d.date)}',
                              style: const TextStyle(fontSize: 12, color: MobileColors.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
