import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../data/patient_portal_repository.dart';
import '../../domain/patient_portal_models.dart';
import '../layout/patient_scaffold.dart';

class PatientConsultationsScreen extends StatefulWidget {
  const PatientConsultationsScreen({super.key});

  @override
  State<PatientConsultationsScreen> createState() => _PatientConsultationsScreenState();
}

class _PatientConsultationsScreenState extends State<PatientConsultationsScreen> {
  PatientConsultationItem? _selectedConsultation;

  @override
  void initState() {
    super.initState();
    final list = context.read<PatientPortalRepository>().consultations;
    if (list.isNotEmpty) {
      _selectedConsultation = list.first;
    }
  }

  void _showDiscrepancyDialog(BuildContext context, PatientConsultationItem item) {
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.report_problem_outlined, color: Color(0xFFD97706)),
            SizedBox(width: 8),
            Text('Reportar Consulta / Solicitar Aclaración', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Consulta con ${item.doctorName} (${item.date.day}/${item.date.month}/${item.date.year})',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              const SizedBox(height: 10),
              const Text(
                'Si detectas algún error de registro en tus síntomas o indicación, puedes enviar un mensaje administrativo a la secretaría del policlínico para su revisión.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Observación o aclaración',
                  hintText: 'Detalla el aspecto a corregir...',
                  border: OutlineInputBorder(),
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
                  content: Text('Mensaje de aclaración enviado a la secretaría médica'),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
            child: const Text('Enviar Aclaración'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final consultations = repo.consultations;
    return PatientScaffold(
      currentRoute: '/patient/consultations',
      title: 'Mis Consultas',
      subtitle: 'Revisa las atenciones e indicaciones de tu doctora tratante',
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWideBody = constraints.maxWidth >= 900;
          final isCompact = constraints.maxWidth < 540;
          if (isWideBody) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 350,
                    child: SingleChildScrollView(
                      child: _buildConsultationsList(consultations),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: _selectedConsultation != null
                        ? SingleChildScrollView(
                            child: _buildConsultationDetail(context, _selectedConsultation!),
                          )
                        : const Center(child: Text('Selecciona una consulta para ver su detalle')),
                  ),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: EdgeInsets.all(isCompact ? 14 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildConsultationsList(consultations),
                if (_selectedConsultation != null) ...[
                  const SizedBox(height: 20),
                  _buildConsultationDetail(context, _selectedConsultation!),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildConsultationsList(List<PatientConsultationItem> list) {
    return Container(
      padding: const EdgeInsets.all(16),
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
              const Text(
                'Atenciones Registradas',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('${list.length} publicadas', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...list.map((c) {
            final isSelected = _selectedConsultation?.id == c.id;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () {
                  setState(() {
                    _selectedConsultation = c;
                  });
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFF0FDFA) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? const Color(0xFF0D9488) : const Color(0xFFE2E8F0),
                      width: isSelected ? 1.6 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${c.date.day}/${c.date.month}/${c.date.year}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0D9488)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text('Publicada', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        c.doctorName,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                      Text(
                        c.specialty,
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        c.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildConsultationDetail(BuildContext context, PatientConsultationItem c) {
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
          // Header
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.doctorName,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                  ),
                  Text(
                    '${c.specialty} • ${c.institution}',
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: () => _showDiscrepancyDialog(context, c),
                icon: const Icon(Icons.help_outline_rounded, size: 16),
                label: const Text('Solicitar aclaración', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF64748B),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_month_rounded, size: 16, color: Color(0xFF0D9488)),
                  const SizedBox(width: 6),
                  Text(
                    'Fecha de atención: ${c.date.day}/${c.date.month}/${c.date.year} a las ${c.date.hour}:${c.date.minute.toString().padLeft(2, '0')} hrs',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF10B981)),
                  const SizedBox(width: 6),
                  Text(
                    'Publicado: ${c.publishedDate.day}/${c.publishedDate.month}/${c.publishedDate.year}',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF10B981), fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 16),

          // Resumen de atención publicado
          const Text('Resumen Clínico Autorizado:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              c.summary,
              style: const TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.45),
            ),
          ),
          const SizedBox(height: 16),

          // Síntomas compartidos
          const Text('Síntomas Evaluados y Registrados:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: c.sharedSymptoms.map((s) {
              return Chip(
                avatar: const Icon(Icons.check_rounded, size: 14, color: Color(0xFF0D9488)),
                label: Text(s, style: const TextStyle(fontSize: 11.5, color: Color(0xFF1E293B))),
                backgroundColor: const Color(0xFFF0FDFA),
                side: const BorderSide(color: Color(0xFFCCFBF1)),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Indicaciones y Tratamiento
          const Text('Indicaciones y Plan Terapéutico:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
          const SizedBox(height: 8),
          ...c.indications.map((ind) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.medication_rounded, size: 16, color: Color(0xFF7C3AED)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ind,
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 16),

          // Estudios vinculados
          const Text('Estudios Diagnósticos Asociados:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            children: c.linkedStudies.map((est) {
              return ActionChip(
                avatar: const Icon(Icons.biotech_rounded, size: 16, color: Color(0xFF0D9488)),
                label: Text(est, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF0D9488))),
                backgroundColor: const Color(0xFFF0FDFA),
                onPressed: () => context.go('/patient/studies'),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Próximos pasos
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              children: [
                const Icon(Icons.alt_route_rounded, color: Color(0xFF2563EB), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Próximos Pasos Clínicos:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF))),
                      Text(c.nextSteps, style: const TextStyle(fontSize: 12, color: Color(0xFF1E3A8A))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
