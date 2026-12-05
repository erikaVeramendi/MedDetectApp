import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/lab_order_repository.dart';
import '../domain/lab_order_model.dart';

class LabResultsEntryScreen extends StatefulWidget {
  final String? initialOrderId;

  const LabResultsEntryScreen({super.key, this.initialOrderId});

  @override
  State<LabResultsEntryScreen> createState() => _LabResultsEntryScreenState();
}

class _LabResultsEntryScreenState extends State<LabResultsEntryScreen> {
  String? _selectedOrderId;
  final List<Map<String, dynamic>> _parameters = [];
  final TextEditingController _sampleDateCtrl = TextEditingController(text: '21/10/2026 18:30');
  final TextEditingController _processDateCtrl = TextEditingController(text: '21/10/2026 19:15');
  final TextEditingController _generalObsCtrl = TextEditingController();
  String _sourceType = 'Registro Manual Autorizado';
  final bool _isDuplicateWarningVisible = false;

  @override
  void initState() {
    super.initState();
    _selectedOrderId = widget.initialOrderId ?? 'lab_013'; // Gasometría en proceso
    _loadOrderData();
  }

  void _loadOrderData() {
    final repo = context.read<LabOrderRepository>();
    final order = repo.getOrderById(_selectedOrderId ?? '');
    _parameters.clear();

    if (order != null && order.parameters.isNotEmpty) {
      for (final p in order.parameters) {
        _parameters.add({
          'id': p.id,
          'name': TextEditingController(text: p.name),
          'value': TextEditingController(text: p.value),
          'unit': TextEditingController(text: p.unit),
          'ref': TextEditingController(text: p.referenceRange),
          'obs': TextEditingController(text: p.observation),
          'isOutOfRange': p.isOutOfRange,
        });
      }
    } else {
      // Default template: Gasometría Arterial
      _loadGasometryTemplate();
    }
  }

  void _loadGasometryTemplate() {
    _parameters.clear();
    final template = [
      {'name': 'pH Arterial', 'value': '7.34', 'unit': 'pH', 'ref': '7.35 - 7.45', 'obs': 'Acidemia respiratoria leve', 'isOutOfRange': true},
      {'name': 'PaO2', 'value': '62.0', 'unit': 'mmHg', 'ref': '80.0 - 100.0', 'obs': 'Hipoxemia moderada en aire ambiente', 'isOutOfRange': true},
      {'name': 'PaCO2', 'value': '49.8', 'unit': 'mmHg', 'ref': '35.0 - 45.0', 'obs': 'Hipercapnia moderada', 'isOutOfRange': true},
      {'name': 'HCO3-', 'value': '26.8', 'unit': 'mmol/L', 'ref': '22.0 - 26.0', 'obs': 'Compensación metabólica inicial', 'isOutOfRange': true},
      {'name': 'SatO2', 'value': '89.5', 'unit': '%', 'ref': '95.0 - 100.0', 'obs': '', 'isOutOfRange': true},
      {'name': 'Lactato', 'value': '1.3', 'unit': 'mmol/L', 'ref': '0.5 - 2.0', 'obs': 'Normal', 'isOutOfRange': false},
    ];

    for (int i = 0; i < template.length; i++) {
      final t = template[i];
      _parameters.add({
        'id': 'param_$i',
        'name': TextEditingController(text: t['name'] as String),
        'value': TextEditingController(text: t['value'] as String),
        'unit': TextEditingController(text: t['unit'] as String),
        'ref': TextEditingController(text: t['ref'] as String),
        'obs': TextEditingController(text: t['obs'] as String),
        'isOutOfRange': t['isOutOfRange'] as bool,
      });
    }
  }

  void _loadHemogramTemplate() {
    setState(() {
      _parameters.clear();
      final template = [
        {'name': 'Leucocitos Totales', 'value': '9800', 'unit': '/uL', 'ref': '4500 - 10000', 'obs': 'Normal', 'isOutOfRange': false},
        {'name': 'Neutrófilos Absolutos', 'value': '6400', 'unit': '/uL', 'ref': '1800 - 7000', 'obs': '', 'isOutOfRange': false},
        {'name': 'Eosinófilos Absolutos', 'value': '620', 'unit': '/uL', 'ref': '50 - 350', 'obs': 'Eosinofilia reactiva', 'isOutOfRange': true},
        {'name': 'Hemoglobina', 'value': '13.5', 'unit': 'g/dL', 'ref': '12.0 - 15.5', 'obs': '', 'isOutOfRange': false},
        {'name': 'Hematocrito', 'value': '41.2', 'unit': '%', 'ref': '37.0 - 47.0', 'obs': '', 'isOutOfRange': false},
        {'name': 'Plaquetas', 'value': '280000', 'unit': '/uL', 'ref': '150000 - 400000', 'obs': '', 'isOutOfRange': false},
      ];

      for (int i = 0; i < template.length; i++) {
        final t = template[i];
        _parameters.add({
          'id': 'hemo_$i',
          'name': TextEditingController(text: t['name'] as String),
          'value': TextEditingController(text: t['value'] as String),
          'unit': TextEditingController(text: t['unit'] as String),
          'ref': TextEditingController(text: t['ref'] as String),
          'obs': TextEditingController(text: t['obs'] as String),
          'isOutOfRange': t['isOutOfRange'] as bool,
        });
      }
    });
  }

  @override
  void dispose() {
    _sampleDateCtrl.dispose();
    _processDateCtrl.dispose();
    _generalObsCtrl.dispose();
    for (final p in _parameters) {
      (p['name'] as TextEditingController).dispose();
      (p['value'] as TextEditingController).dispose();
      (p['unit'] as TextEditingController).dispose();
      (p['ref'] as TextEditingController).dispose();
      (p['obs'] as TextEditingController).dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labRepo = context.watch<LabOrderRepository>();
    final allOrders = labRepo.orders;
    final order = labRepo.getOrderById(_selectedOrderId ?? '') ?? allOrders.first;

    return AppScaffold(
      currentRoute: '/lab/results',
      title: 'Registro de Resultados Analíticos',
      subtitle: 'Formulario estructurado de parámetros, rangos de referencia y trazabilidad técnica',
      actions: [
        OutlinedButton.icon(
          onPressed: () => _saveAsDraft(context, order),
          icon: const Icon(Icons.save_outlined, size: 16),
          label: const Text('Guardar Borrador'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          onPressed: () => _sendToValidation(context, order),
          icon: const Icon(Icons.send_rounded, size: 16),
          label: const Text('Enviar a Validación'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7C3AED),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Study Selector & General Info Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedOrderId,
                          decoration: const InputDecoration(
                            labelText: 'Seleccionar Estudio a Procesar *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: allOrders.map((o) {
                            return DropdownMenuItem(
                              value: o.id,
                              child: Text('${o.requestCode} — ${o.patientName} (${o.studyName})'),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _selectedOrderId = val;
                                _loadOrderData();
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Preset templates
                      OutlinedButton.icon(
                        onPressed: _loadGasometryTemplate,
                        icon: const Icon(Icons.air, size: 16),
                        label: const Text('Plantilla Gasometría'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _loadHemogramTemplate,
                        icon: const Icon(Icons.bloodtype, size: 16),
                        label: const Text('Plantilla Hemograma'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 12),

                  // Metadata Grid
                  Row(
                    children: [
                      _buildMetaField('Código Solicitud', order.requestCode),
                      _buildMetaField('Paciente', '${order.patientName} (${order.patientClinicalId})'),
                      _buildMetaField('Tipo de Prueba', order.studyName),
                      _buildMetaField('Categoría', order.testCategory),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildMetaField('Médico Solicitante', order.requestingDoctor),
                      _buildMetaField('Procedencia', order.source),
                      _buildMetaField('Responsable Registro', 'Tec. Manuel González'),
                      _buildMetaField('Estado Actual', order.status.label),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Dates and Source Type
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _sampleDateCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Fecha y Hora Toma de Muestra *',
                            border: OutlineInputBorder(),
                            isDense: true,
                            prefixIcon: Icon(Icons.calendar_today_rounded, size: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _processDateCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Fecha y Hora de Procesamiento *',
                            border: OutlineInputBorder(),
                            isDense: true,
                            prefixIcon: Icon(Icons.access_time_rounded, size: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _sourceType,
                          decoration: const InputDecoration(
                            labelText: 'Procedencia de Datos *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'Registro Manual Autorizado', child: Text('Registro Manual Autorizado')),
                            DropdownMenuItem(value: 'Documento Importado (PDF/HL7)', child: Text('Documento Importado (PDF/HL7)')),
                            DropdownMenuItem(value: 'Interfaz Directa Analizador', child: Text('Interfaz Directa Analizador')),
                          ],
                          onChanged: (v) => setState(() => _sourceType = v ?? _sourceType),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (_isDuplicateWarningVisible) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Row(
                  children: const [
                    Icon(Icons.warning_rounded, color: Color(0xFFD97706)),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Aviso de integridad: Se detectó un estudio similar para este paciente en las últimas 24 hrs. Verifique que no se trate de una duplicación accidental.',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Parameters Table
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Parámetros Estructurados del Estudio',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.heading,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _addNewParameter,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Agregar Parámetro'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Headers
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: const [
                        Expanded(flex: 3, child: Text('Parámetro', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        SizedBox(width: 8),
                        Expanded(flex: 2, child: Text('Resultado *', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        SizedBox(width: 8),
                        Expanded(flex: 2, child: Text('Unidad', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        SizedBox(width: 8),
                        Expanded(flex: 2, child: Text('Rango Referencia', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        SizedBox(width: 8),
                        Expanded(flex: 3, child: Text('Observación Técnica', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        SizedBox(width: 40, child: Text('', textAlign: TextAlign.center)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Dynamic Parameter Rows
                  ..._parameters.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final p = entry.value;
                    final isOutOfRange = p['isOutOfRange'] as bool;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: p['name'] as TextEditingController,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: p['value'] as TextEditingController,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isOutOfRange ? const Color(0xFFDC2626) : AppColors.heading,
                              ),
                              decoration: InputDecoration(
                                border: const OutlineInputBorder(),
                                isDense: true,
                                fillColor: isOutOfRange ? const Color(0xFFFEF2F2) : null,
                                filled: isOutOfRange,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: p['unit'] as TextEditingController,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: p['ref'] as TextEditingController,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: p['obs'] as TextEditingController,
                              decoration: const InputDecoration(
                                hintText: 'Observación...',
                                border: OutlineInputBorder(),
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 40,
                            child: IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626), size: 18),
                              onPressed: () {
                                setState(() {
                                  _parameters.removeAt(idx);
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  const SizedBox(height: 18),
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 12),

                  // Technical General Observation
                  const Text(
                    'Observaciones Técnicas Generales del Procesamiento:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.heading),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _generalObsCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Ingrese observaciones de calidad, equipo analítico utilizado, calibración o control...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaField(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.heading)),
        ],
      ),
    );
  }

  void _addNewParameter() {
    setState(() {
      _parameters.add({
        'id': 'param_${DateTime.now().millisecondsSinceEpoch}',
        'name': TextEditingController(text: 'Nuevo Parámetro'),
        'value': TextEditingController(),
        'unit': TextEditingController(text: 'mg/dL'),
        'ref': TextEditingController(text: 'Rango ref.'),
        'obs': TextEditingController(),
        'isOutOfRange': false,
      });
    });
  }

  List<LabParameterItem> _collectParameters() {
    return _parameters.map((p) {
      final name = (p['name'] as TextEditingController).text;
      final val = (p['value'] as TextEditingController).text;
      final unit = (p['unit'] as TextEditingController).text;
      final ref = (p['ref'] as TextEditingController).text;
      final obs = (p['obs'] as TextEditingController).text;
      return LabParameterItem(
        id: p['id'] as String,
        name: name,
        value: val,
        unit: unit,
        referenceRange: ref,
        observation: obs,
      );
    }).toList();
  }

  void _saveAsDraft(BuildContext context, LabStudyOrder order) {
    final params = _collectParameters();
    context.read<LabOrderRepository>().saveResultsDraft(order.id, params);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Borrador guardado exitosamente para ${order.requestCode}. Puede editarlo antes de validación.')),
    );
  }

  void _sendToValidation(BuildContext context, LabStudyOrder order) {
    final params = _collectParameters();
    if (params.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debe registrar al menos un parámetro antes de enviar a validación.')),
      );
      return;
    }
    context.read<LabOrderRepository>().sendToValidation(order.id, params);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Estudio ${order.requestCode} enviado a Revisión y Validación de Calidad.')),
    );
    context.go('/lab/validation');
  }
}
