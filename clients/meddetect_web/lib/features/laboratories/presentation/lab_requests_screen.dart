import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/lab_order_repository.dart';
import '../domain/lab_order_model.dart';

class LabRequestsScreen extends StatefulWidget {
  const LabRequestsScreen({super.key});

  @override
  State<LabRequestsScreen> createState() => _LabRequestsScreenState();
}

class _LabRequestsScreenState extends State<LabRequestsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedFilter = 'todas'; // 'todas', 'recibidas', 'aceptadas', 'urgentes'
  String _categoryFilter = 'Todas';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labRepo = context.watch<LabOrderRepository>();
    final allOrders = labRepo.orders;

    final requests = allOrders.where((o) {
      // Status filter
      if (_selectedFilter == 'recibidas' && o.status != LabStudyStatus.recibido) return false;
      if (_selectedFilter == 'aceptadas' && o.status != LabStudyStatus.aceptado) return false;
      if (_selectedFilter == 'urgentes' && o.priority != LabRequestPriority.urgente) return false;

      // Category filter
      if (_categoryFilter != 'Todas' && o.testCategory != _categoryFilter) return false;

      // Text search
      final q = _searchCtrl.text.trim().toLowerCase();
      if (q.isNotEmpty) {
        final match = o.requestCode.toLowerCase().contains(q) ||
            o.patientName.toLowerCase().contains(q) ||
            o.patientClinicalId.toLowerCase().contains(q) ||
            o.studyName.toLowerCase().contains(q) ||
            o.requestingDoctor.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();

    return AppScaffold(
      currentRoute: '/lab/requests',
      title: 'Solicitudes de Estudios',
      subtitle: 'Bandeja de recepción, solicitudes médicas y recepción manual autorizada',
      actions: [
        ElevatedButton.icon(
          onPressed: () => _showManualReceptionDialog(context),
          icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
          label: const Text('Recepción Manual Autorizada'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ],
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Filter Bar & Search
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Buscar por código, paciente o estudio...',
                        prefixIcon: Icon(Icons.search_rounded, size: 20, color: AppColors.textSecondary),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                          borderSide: BorderSide(color: AppColors.border),
                        ),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Filter Pills
                  Wrap(
                    spacing: 8,
                    children: [
                      _buildFilterChip('Todas', 'todas'),
                      _buildFilterChip('Recibidas', 'recibidas'),
                      _buildFilterChip('Aceptadas', 'aceptadas'),
                      _buildFilterChip('Prioritarias / Urgentes', 'urgentes'),
                    ],
                  ),
                  const SizedBox(width: 14),
                  // Category Dropdown
                  DropdownButton<String>(
                    value: _categoryFilter,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'Todas', child: Text('Todas las categorías')),
                      DropdownMenuItem(value: 'Gasometría', child: Text('Gasometría')),
                      DropdownMenuItem(value: 'Hematología', child: Text('Hematología')),
                      DropdownMenuItem(value: 'Inmunología', child: Text('Inmunología')),
                      DropdownMenuItem(value: 'Microbiología', child: Text('Microbiología')),
                      DropdownMenuItem(value: 'Bioquímica', child: Text('Bioquímica')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _categoryFilter = val);
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Requests Table
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: requests.isEmpty
                    ? const Center(
                        child: Text(
                          'No hay solicitudes que coincidan con los filtros aplicados.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SingleChildScrollView(
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                            horizontalMargin: 20,
                            columnSpacing: 16,
                            columns: const [
                              DataColumn(label: Text('Código', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                              DataColumn(label: Text('Paciente & ID Clínico', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                              DataColumn(label: Text('Estudio Solicitado', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                              DataColumn(label: Text('Solicitante / Procedencia', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                              DataColumn(label: Text('Fecha', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                              DataColumn(label: Text('Prioridad', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                              DataColumn(label: Text('Estado', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                              DataColumn(label: Text('Acciones', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                            ],
                            rows: requests.map((order) {
                              return DataRow(
                                cells: [
                                  DataCell(
                                    Text(
                                      order.requestCode,
                                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary, fontSize: 12.5),
                                    ),
                                    onTap: () => _showOrderDetail(context, order),
                                  ),
                                  DataCell(
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(order.patientName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.heading)),
                                        Text(order.patientClinicalId, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                      ],
                                    ),
                                    onTap: () => _showOrderDetail(context, order),
                                  ),
                                  DataCell(
                                    Text(order.studyName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
                                  ),
                                  DataCell(
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(order.requestingDoctor, style: const TextStyle(fontSize: 12, color: AppColors.heading)),
                                        if (order.externalLabName != null)
                                          Text(order.externalLabName!, style: const TextStyle(fontSize: 10.5, color: Color(0xFF0284C7))),
                                      ],
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      '${order.requestDate.hour.toString().padLeft(2, '0')}:${order.requestDate.minute.toString().padLeft(2, '0')} hrs',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                    ),
                                  ),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: order.priority.bgColor,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        order.priority.label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: order.priority.color,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: order.status.bgColor,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: order.status.color.withValues(alpha: 0.3)),
                                      ),
                                      child: Text(
                                        order.status.label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: order.status.color,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (order.status == LabStudyStatus.recibido)
                                          IconButton(
                                            icon: const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF0284C7), size: 19),
                                            tooltip: 'Aceptar Solicitud',
                                            onPressed: () {
                                              labRepo.acceptRequest(order.id);
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('Solicitud ${order.requestCode} aceptada por el laboratorio')),
                                              );
                                            },
                                          ),
                                        if (order.status == LabStudyStatus.aceptado)
                                          IconButton(
                                            icon: const Icon(Icons.play_circle_outline_rounded, color: Color(0xFFD97706), size: 19),
                                            tooltip: 'Marcar En Proceso',
                                            onPressed: () {
                                              labRepo.markInProcess(order.id);
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('Estudio ${order.requestCode} marcado en proceso')),
                                              );
                                            },
                                          ),
                                        IconButton(
                                          icon: const Icon(Icons.visibility_outlined, color: AppColors.primary, size: 19),
                                          tooltip: 'Ver Detalle',
                                          onPressed: () => _showOrderDetail(context, order),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 19),
                                          tooltip: 'Registrar Incidencia',
                                          onPressed: () => _showRegisterIncidentDialog(context, order),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _selectedFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) {
        if (val) setState(() => _selectedFilter = value);
      },
      selectedColor: AppColors.surfaceBlue,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? AppColors.primary : AppColors.textSecondary,
      ),
    );
  }

  void _showOrderDetail(BuildContext context, LabStudyOrder order) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBlue,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.description_outlined, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Solicitud ${order.requestCode}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(order.studyName, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 580,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow('Identificación Paciente:', '${order.patientName} (ID: ${order.patientClinicalId})'),
                  _buildDetailRow('Categoría:', order.testCategory),
                  _buildDetailRow('Procedencia:', '${order.source} ${order.externalLabName != null ? '(${order.externalLabName})' : ''}'),
                  _buildDetailRow('Médico Solicitante:', order.requestingDoctor),
                  _buildDetailRow('Fecha y Hora:', '${order.requestDate}'),
                  _buildDetailRow('Prioridad:', order.priority.label),
                  _buildDetailRow('Estado Actual:', order.status.label),
                  const SizedBox(height: 12),
                  const Text('Indicaciones Clínicas para Laboratorio:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.heading)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      order.clinicalIndications.isNotEmpty ? order.clinicalIndications : 'Sin indicaciones adicionales.',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.heading),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Historial de Cambios de Estado:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.heading)),
                  const SizedBox(height: 8),
                  ...order.statusTimeline.map((t) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            const Icon(Icons.check, size: 14, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Expanded(child: Text(t, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.go('/lab/results');
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Abrir Registro de Resultados', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showManualReceptionDialog(BuildContext context) {
    final patientNameCtrl = TextEditingController();
    final patientIdCtrl = TextEditingController();
    final studyNameCtrl = TextEditingController(text: 'Gasometría Arterial');
    final externalLabCtrl = TextEditingController(text: 'Laboratorio AndesLab Bioquímica');
    final indicationsCtrl = TextEditingController();
    String selectedCategory = 'Gasometría';
    LabRequestPriority priority = LabRequestPriority.normal;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: const Text('Recepción Manual Autorizada de Estudio', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Registro de solicitud física o externa autorizada cuando el centro no cuenta con API directa.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: patientNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nombre Completo del Paciente *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: patientIdCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Identificador Clínico Único (HC / RUN) *',
                          helperText: 'El paciente debe vincularse mediante identificador único, no solo nombre',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: studyNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Estudio Solicitado *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: externalLabCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Procedencia / Laboratorio de Origen *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedCategory,
                              decoration: const InputDecoration(labelText: 'Categoría', border: OutlineInputBorder(), isDense: true),
                              items: const [
                                DropdownMenuItem(value: 'Gasometría', child: Text('Gasometría')),
                                DropdownMenuItem(value: 'Hematología', child: Text('Hematología')),
                                DropdownMenuItem(value: 'Inmunología', child: Text('Inmunología')),
                                DropdownMenuItem(value: 'Bioquímica', child: Text('Bioquímica')),
                                DropdownMenuItem(value: 'Microbiología', child: Text('Microbiología')),
                              ],
                              onChanged: (v) => setDialogState(() => selectedCategory = v ?? 'Gasometría'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<LabRequestPriority>(
                              initialValue: priority,
                              decoration: const InputDecoration(labelText: 'Prioridad', border: OutlineInputBorder(), isDense: true),
                              items: const [
                                DropdownMenuItem(value: LabRequestPriority.normal, child: Text('Normal')),
                                DropdownMenuItem(value: LabRequestPriority.urgente, child: Text('Prioritaria / Urgente')),
                              ],
                              onChanged: (v) => setDialogState(() => priority = v ?? LabRequestPriority.normal),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: indicationsCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Indicaciones Clínicas / Observaciones de Recepción',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (patientNameCtrl.text.isEmpty || patientIdCtrl.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Ingrese el nombre y el identificador clínico del paciente.')),
                      );
                      return;
                    }
                    context.read<LabOrderRepository>().registerAuthorizedManualReception(
                          patientName: patientNameCtrl.text.trim(),
                          patientClinicalId: patientIdCtrl.text.trim(),
                          studyName: studyNameCtrl.text.trim(),
                          testCategory: selectedCategory,
                          source: 'Recepción Manual Externa',
                          externalLabName: externalLabCtrl.text.trim(),
                          priority: priority,
                          clinicalIndications: indicationsCtrl.text.trim(),
                          registeredBy: 'Tec. Manuel González',
                        );
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Recepción manual autorizada registrada exitosamente.')),
                    );
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                  child: const Text('Registrar Recepción', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showRegisterIncidentDialog(BuildContext context, LabStudyOrder order) {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Registrar Incidencia: ${order.requestCode}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de Incidencia * (ej. Muestra insuficiente, Hemólisis, Faltan datos)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Descripción detallada de la incidencia *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                if (titleCtrl.text.isEmpty) return;
                final incident = LabIncidentItem(
                  id: 'INC-2026-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}',
                  studyCode: order.requestCode,
                  title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  createdAt: DateTime.now(),
                  createdBy: 'Tec. Manuel González',
                  assignedTo: order.requestingDoctor,
                  status: 'Abierta',
                );
                context.read<LabOrderRepository>().addIncident(incident);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Incidencia registrada y vinculada a la solicitud.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              child: const Text('Registrar Incidencia', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 170,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: AppColors.heading)),
          ),
        ],
      ),
    );
  }
}
