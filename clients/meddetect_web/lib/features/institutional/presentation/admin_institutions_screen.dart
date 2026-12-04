import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/admin_repository.dart';

class AdminInstitutionsScreen extends StatelessWidget {
  const AdminInstitutionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final adminRepo = context.watch<AdminRepository>();
    final institutions = adminRepo.institutions;

    return AppScaffold(
      currentRoute: '/admin/institutions',
      title: 'Instituciones y Centros Hospitalarios',
      subtitle: 'Configuración de centros médicos, segmentación por servicios y límites operativos',
      actions: [
        ElevatedButton.icon(
          onPressed: () => _showRegisterInstitutionDialog(context, adminRepo),
          icon: const Icon(Icons.add_business_rounded, size: 16),
          label: const Text('Registrar Nuevo Centro'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // Architecture Isolation Notice
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: Row(
              children: [
                const Icon(Icons.apartment_rounded, color: Color(0xFF16A34A), size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Aislamiento Multi-Centro y Ámbito Institucional',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF166534)),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Las consultas clínicas, estudios radiológicos y determinaciones de laboratorio quedan asociadas estrictamente a su ámbito institucional. Esto impide que usuarios de un hospital visualicen historiales o documentos de otro centro sin derivación médica explícita.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF15803D)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Institutions Cards Grid
          ...institutions.map((inst) {
            final usedPct = (inst.storageUsedGb / inst.storageLimitGb).clamp(0.0, 1.0);

            return Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceBlue,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.local_hospital_rounded, color: AppColors.primary, size: 24),
                              ),
                              const SizedBox(width: 14),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(inst.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.heading)),
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF1F5F9),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: const Color(0xFFCBD5E1)),
                                        ),
                                        child: Text(
                                          inst.code,
                                          style: const TextStyle(fontFamily: 'monospace', fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${inst.address} • Tel: ${inst.phone}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFF86EFAC)),
                            ),
                            child: Row(
                              children: const [
                                Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF16A34A)),
                                SizedBox(width: 6),
                                Text(
                                  'Habilitada',
                                  style: TextStyle(color: Color(0xFF16A34A), fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),
                      const Divider(height: 1, color: AppColors.border),
                      const SizedBox(height: 18),

                      // Metadata and Quota
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left: Departments
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Servicios y Áreas Clínicas Activas:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.heading)),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: inst.departments.map((dept) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.background,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: AppColors.border),
                                      ),
                                      child: Text(dept, style: const TextStyle(fontSize: 11, color: AppColors.heading)),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 24),

                          // Right: Storage Quota & Users Count
                          Expanded(
                            flex: 2,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('Cuota de Almacenamiento', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                      Text(
                                        '${inst.storageUsedGb.toStringAsFixed(1)} / ${inst.storageLimitGb.toStringAsFixed(0)} GB',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  LinearProgressIndicator(
                                    value: usedPct,
                                    color: AppColors.primary,
                                    backgroundColor: AppColors.surfaceBlue,
                                    minHeight: 6,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('Personal Asignado:', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                      Text(
                                        '${inst.activeUsersCount} usuarios activos',
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.heading),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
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

  void _showRegisterInstitutionDialog(BuildContext context, AdminRepository repo) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final deptsCtrl = TextEditingController(text: 'Medicina Respiratoria, Radiodiagnóstico, Laboratorio Clínico');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: const [
              Icon(Icons.add_business_rounded, color: AppColors.primary),
              SizedBox(width: 10),
              Text('Registrar Centro Hospitalario', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Nombre de la Institución *', border: OutlineInputBorder(), isDense: true),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: codeCtrl,
                      decoration: const InputDecoration(labelText: 'Código Único Interno *', hintText: 'Ej. HCC-SCL', border: OutlineInputBorder(), isDense: true),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: addressCtrl,
                      decoration: const InputDecoration(labelText: 'Dirección *', border: OutlineInputBorder(), isDense: true),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneCtrl,
                      decoration: const InputDecoration(labelText: 'Teléfono de Contacto *', border: OutlineInputBorder(), isDense: true),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: deptsCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Servicios Clínicos (separados por coma) *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                  ],
                ),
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
                if (formKey.currentState?.validate() ?? false) {
                  final depts = deptsCtrl.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
                  repo.createInstitution(
                    name: nameCtrl.text.trim(),
                    code: codeCtrl.text.trim(),
                    address: addressCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    departments: depts,
                  );
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Centro ${nameCtrl.text.trim()} registrado exitosamente.'),
                      backgroundColor: const Color(0xFF16A34A),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              child: const Text('Registrar Institución'),
            ),
          ],
        );
      },
    );
  }
}
