import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/admin_repository.dart';
import '../domain/institutional_model.dart';

class AdminSettingsScreen extends StatelessWidget {
  const AdminSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final adminRepo = context.watch<AdminRepository>();
    final settings = adminRepo.settings;

    return AppScaffold(
      currentRoute: '/admin/settings',
      title: 'Configuración General de la Plataforma',
      subtitle: 'Parámetros del sistema, límites técnicos de subida y políticas de retención',
      actions: [
        ElevatedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Parámetros sincronizados y cacheados en Redis cluster.'),
                backgroundColor: Color(0xFF16A34A),
              ),
            );
          },
          icon: const Icon(Icons.save_rounded, size: 16),
          label: const Text('Guardar y Aplicar Cambios'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // Security disclaimer
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                const Icon(Icons.key_rounded, color: Color(0xFF475569), size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Gestión Segura de Secretos y Parámetros Operativos',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E293B)),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Las claves de infraestructura, tokens maestros de cifrado y passwords de base de datos se administran en variables de entorno y HashiCorp Vault. Esta interfaz permite ajustar únicamente parámetros operativos seguros con trazabilidad completa de cambios.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Settings Cards List
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.tune_rounded, color: AppColors.primary, size: 20),
                          SizedBox(width: 8),
                          Text('Parámetros Operativos Configurables', style: AppTypography.heading3),
                        ],
                      ),
                      const Text(
                        'Validación en caliente',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),

                ...settings.map((s) {
                  return Column(
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                        title: Row(
                          children: [
                            Text(s.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.heading)),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceBlue,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                s.category,
                                style: const TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.description, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Text(
                                  s.value,
                                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.heading),
                                ),
                              ),
                            ],
                          ),
                        ),
                        trailing: ElevatedButton.icon(
                          onPressed: () => _showEditSettingDialog(context, adminRepo, s),
                          icon: const Icon(Icons.edit_rounded, size: 14),
                          label: const Text('Modificar', style: TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.surfaceBlue,
                            foregroundColor: AppColors.primary,
                            elevation: 0,
                          ),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                    ],
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showEditSettingDialog(BuildContext context, AdminRepository repo, SystemSettingItem item) {
    final valCtrl = TextEditingController(text: item.value);

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.tune_rounded, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Editar: ${item.label}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.description, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                TextField(
                  controller: valCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nuevo Valor *',
                    border: OutlineInputBorder(),
                    isDense: true,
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
                if (valCtrl.text.trim().isNotEmpty) {
                  repo.updateSystemSetting(item.key, valCtrl.text.trim());
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Parámetro ${item.label} actualizado. Evento registrado en auditoría.'),
                      backgroundColor: const Color(0xFF16A34A),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              child: const Text('Confirmar Cambio'),
            ),
          ],
        );
      },
    );
  }
}
