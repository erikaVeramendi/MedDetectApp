import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/admin_repository.dart';
import '../domain/institutional_model.dart';

class AdminIncidentsScreen extends StatefulWidget {
  const AdminIncidentsScreen({super.key});

  @override
  State<AdminIncidentsScreen> createState() => _AdminIncidentsScreenState();
}

class _AdminIncidentsScreenState extends State<AdminIncidentsScreen> {
  String _selectedSeverityFilter = 'Todas';
  String _selectedStatusFilter = 'Todos';

  @override
  Widget build(BuildContext context) {
    final adminRepo = context.watch<AdminRepository>();
    final incidents = adminRepo.incidents;

    final filteredIncidents = incidents.where((i) {
      final matchesSeverity = _selectedSeverityFilter == 'Todas' || i.severity == _selectedSeverityFilter;
      final matchesStatus = _selectedStatusFilter == 'Todos' ||
          (_selectedStatusFilter == 'Abiertas' && (i.status == 'Abierta' || i.status == 'En investigación')) ||
          (_selectedStatusFilter == 'Resueltas' && (i.status == 'Resuelta' || i.status == 'Cerrada'));
      return matchesSeverity && matchesStatus;
    }).toList();

    return AppScaffold(
      currentRoute: '/admin/incidents',
      title: 'Gestión de Incidencias Técnicas y Notificaciones',
      subtitle: 'Investigación, resolución y seguimiento del ciclo de vida de fallas operativas',
      actions: [
        ElevatedButton.icon(
          onPressed: () => _showCreateIncidentDialog(context, adminRepo),
          icon: const Icon(Icons.add_alert_rounded, size: 16),
          label: const Text('Registrar Incidencia'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // Clinical Privacy Notice
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(Icons.privacy_tip_rounded, color: Color(0xFFDC2626), size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Aislamiento de Diagnósticos Clínicos durante la Investigación Técnica',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF991B1B)),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Si un médico o tecnólogo de laboratorio reporta un error de inferencia o carga de documento, el administrador investiga los logs técnicos y parámetros del componente sin obtener acceso automático al expediente clínico completo del paciente.',
                        style: TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Filters Bar
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Text('Filtrar por Severidad:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 10),
                  DropdownButton<String>(
                    value: _selectedSeverityFilter,
                    items: const [
                      DropdownMenuItem(value: 'Todas', child: Text('Todas las severidades')),
                      DropdownMenuItem(value: 'Crítica', child: Text('Crítica')),
                      DropdownMenuItem(value: 'Alta', child: Text('Alta')),
                      DropdownMenuItem(value: 'Media', child: Text('Media')),
                      DropdownMenuItem(value: 'Baja', child: Text('Baja')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedSeverityFilter = val);
                    },
                  ),
                  const SizedBox(width: 24),
                  const Text('Estado:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 10),
                  DropdownButton<String>(
                    value: _selectedStatusFilter,
                    items: const [
                      DropdownMenuItem(value: 'Todos', child: Text('Todos los estados')),
                      DropdownMenuItem(value: 'Abiertas', child: Text('Abiertas / En investigación')),
                      DropdownMenuItem(value: 'Resueltas', child: Text('Resueltas / Cerradas')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedStatusFilter = val);
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Incidents Cards
          ...filteredIncidents.map((inc) {
            final isResolved = inc.status == 'Resuelta' || inc.status == 'Cerrada';

            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: inc.severityColor.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: inc.severityColor.withValues(alpha: 0.3)),
                                ),
                                child: Text(
                                  inc.severity,
                                  style: TextStyle(color: inc.severityColor, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                inc.id,
                                style: const TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  inc.component,
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF475569), fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: inc.statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: inc.statusColor.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              inc.status,
                              style: TextStyle(color: inc.statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),
                      Text(inc.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.heading)),
                      const SizedBox(height: 6),
                      Text(inc.description, style: const TextStyle(fontSize: 12, color: AppColors.heading)),

                      if (inc.resolutionNotes != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 16),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Resolución técnica: ${inc.resolutionNotes}',
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF15803D), fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 14),
                      const Divider(height: 1, color: AppColors.border),
                      const SizedBox(height: 12),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Reportada: ${inc.createdAt.day}/${inc.createdAt.month}/${inc.createdAt.year} ${inc.createdAt.hour.toString().padLeft(2, '0')}:${inc.createdAt.minute.toString().padLeft(2, '0')} • Responsable: ${inc.assignedTo}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                          if (!isResolved)
                            ElevatedButton.icon(
                              onPressed: () => _showResolveDialog(context, adminRepo, inc),
                              icon: const Icon(Icons.task_alt_rounded, size: 15),
                              label: const Text('Resolver Incidencia'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                            ),
                        ],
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

  void _showResolveDialog(BuildContext context, AdminRepository repo, TechnicalIncidentItem incident) {
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: const [
              Icon(Icons.task_alt_rounded, color: Color(0xFF16A34A)),
              SizedBox(width: 10),
              Text('Registrar Resolución Técnica', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Incidencia: ${incident.id} - ${incident.title}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                const Text('Especifique las acciones correctivas aplicadas en la infraestructura para cerrar este ticket.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Notas de Resolución y Causa Raíz *',
                    hintText: 'Ej. Reiniciado microservicio de inferencia, purga de cache Redis...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final notes = notesCtrl.text.trim().isEmpty ? 'Incidencia solventada tras verificación operativa.' : notesCtrl.text.trim();
                repo.resolveIncident(incident.id, notes);
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Incidencia ${incident.id} marcada como Resuelta.'),
                    backgroundColor: const Color(0xFF16A34A),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
              child: const Text('Confirmar Resolución'),
            ),
          ],
        );
      },
    );
  }

  void _showCreateIncidentDialog(BuildContext context, AdminRepository repo) {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String comp = 'Backend API Gateway';
    String sev = 'Media';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Row(
                children: const [
                  Icon(Icons.add_alert_rounded, color: Color(0xFFDC2626)),
                  SizedBox(width: 10),
                  Text('Registrar Incidencia Técnica', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(labelText: 'Título de la Incidencia *', border: OutlineInputBorder(), isDense: true),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: comp,
                        decoration: const InputDecoration(labelText: 'Componente Afectado *', border: OutlineInputBorder(), isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'Backend API Gateway', child: Text('Backend API Gateway')),
                          DropdownMenuItem(value: 'Base de Datos (PostgreSQL)', child: Text('Base de Datos (PostgreSQL)')),
                          DropdownMenuItem(value: 'Bóveda de Archivos (MinIO S3)', child: Text('Bóveda de Archivos (MinIO S3)')),
                          DropdownMenuItem(value: 'Motor de Inferencia PyTorch', child: Text('Motor de Inferencia PyTorch')),
                          DropdownMenuItem(value: 'Servicio de Voz (Whisper ASR)', child: Text('Servicio de Voz (Whisper ASR)')),
                          DropdownMenuItem(value: 'Broker de Notificaciones', child: Text('Broker de Notificaciones')),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialogState(() => comp = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: sev,
                        decoration: const InputDecoration(labelText: 'Severidad *', border: OutlineInputBorder(), isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'Baja', child: Text('Baja')),
                          DropdownMenuItem(value: 'Media', child: Text('Media')),
                          DropdownMenuItem(value: 'Alta', child: Text('Alta')),
                          DropdownMenuItem(value: 'Crítica', child: Text('Crítica')),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialogState(() => sev = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(labelText: 'Descripción Técnica *', border: OutlineInputBorder()),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (titleCtrl.text.trim().isNotEmpty) {
                      final newId = 'INC-ADM-2026-${(100 + repo.incidents.length + 1)}';
                      repo.createIncident(
                        TechnicalIncidentItem(
                          id: newId,
                          title: titleCtrl.text.trim(),
                          description: descCtrl.text.trim().isEmpty ? 'Incidencia reportada por el administrador.' : descCtrl.text.trim(),
                          component: comp,
                          severity: sev,
                          status: 'Abierta',
                          createdAt: DateTime.now(),
                          assignedTo: 'Dr. Roberto Mendoza',
                        ),
                      );
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Incidencia $newId registrada.'), backgroundColor: const Color(0xFF16A34A)),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
                  child: const Text('Crear Incidencia'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
