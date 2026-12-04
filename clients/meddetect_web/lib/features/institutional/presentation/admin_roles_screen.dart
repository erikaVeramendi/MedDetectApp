import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/admin_repository.dart';

class AdminRolesScreen extends StatelessWidget {
  const AdminRolesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final adminRepo = context.watch<AdminRepository>();
    final permissions = adminRepo.permissions;

    return AppScaffold(
      currentRoute: '/admin/roles',
      title: 'Roles, Permisos y Segregación de Funciones',
      subtitle: 'Definición de privilegios basada en roles (RBAC) y control de acceso backend',
      actions: [
        ElevatedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Matriz de permisos sincronizada con el backend API y reglas de base de datos.'),
                backgroundColor: Color(0xFF16A34A),
              ),
            );
          },
          icon: const Icon(Icons.sync_rounded, size: 16),
          label: const Text('Sincronizar Permisos'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // Security Banner on Backend Enforcement
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              children: [
                const Icon(Icons.shield_rounded, color: Color(0xFFD97706), size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Principio de Separación Estricta de Funciones (Separation of Concerns)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF92400E)),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Los permisos se comprueban en el backend en cada petición REST y WebSocket. El rol de Administrador NO otorga permisos clínicos para alterar diagnósticos, consultas ni validar resultados de laboratorio. Ocultar botones en la interfaz no sustituye la autorización en base de datos.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF78350F)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // 3 Roles Profiles Overview
          Row(
            children: [
              Expanded(
                child: _buildRoleOverviewCard(
                  title: 'Administrador',
                  subtitle: 'Gobernanza y Operación Técnica',
                  icon: Icons.shield_rounded,
                  color: const Color(0xFF7C3AED),
                  bg: const Color(0xFFF5F3FF),
                  description: 'Gestiona cuentas, instituciones, supervisa microservicios, incidencias técnicas, boveda de almacenamiento y auditoría inmutable. Sin acceso clínico directo.',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildRoleOverviewCard(
                  title: 'Médico',
                  subtitle: 'Atención Clínica y Diagnóstico',
                  icon: Icons.medical_services_rounded,
                  color: const Color(0xFF2563EB),
                  bg: const Color(0xFFEFF6FF),
                  description: 'Atiende pacientes, redacta anamnesis, ejecuta modelos diagnósticos de IA, revisa Grad-CAM, emite órdenes de laboratorio y define planes terapéuticos.',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildRoleOverviewCard(
                  title: 'Personal de Laboratorio',
                  subtitle: 'Procesamiento de Estudios',
                  icon: Icons.biotech_rounded,
                  color: const Color(0xFF0D9488),
                  bg: const Color(0xFFF0FDFA),
                  description: 'Recibe solicitudes y muestras, registra parámetros cuantitativos, sube informes oficiales, realiza validación de calidad y publica resultados.',
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Matrix of Permissions Table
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
                          Icon(Icons.table_chart_rounded, color: AppColors.primary, size: 20),
                          SizedBox(width: 8),
                          Text('Matriz Comparativa de Permisos por Rol', style: AppTypography.heading3),
                        ],
                      ),
                      const Text(
                        'Evaluada en cada llamada al API Gateway',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                    columnSpacing: 28,
                    columns: const [
                      DataColumn(label: Text('Área Funcional', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      DataColumn(label: Text('Operación / Funcionalidad', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      DataColumn(label: Text('Administrador', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF7C3AED)))),
                      DataColumn(label: Text('Médico', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF2563EB)))),
                      DataColumn(label: Text('Laboratorio', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0D9488)))),
                      DataColumn(label: Text('Regla y Justificación', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    ],
                    rows: permissions.map((p) {
                      return DataRow(
                        cells: [
                          DataCell(
                            Text(p.area, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.heading)),
                          ),
                          DataCell(
                            Text(p.functionality, style: const TextStyle(fontSize: 12)),
                          ),
                          DataCell(_buildCheckCell(p.adminAllowed, const Color(0xFF7C3AED))),
                          DataCell(_buildCheckCell(p.doctorAllowed, const Color(0xFF2563EB))),
                          DataCell(_buildCheckCell(p.labAllowed, const Color(0xFF0D9488))),
                          DataCell(
                            Text(
                              p.note,
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleOverviewCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color bg,
    required String description,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: color.withValues(alpha: 0.3)),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: color)),
                      Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              description,
              style: const TextStyle(fontSize: 12, color: AppColors.heading, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckCell(bool allowed, Color activeColor) {
    if (allowed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: activeColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_rounded, size: 14, color: activeColor),
            const SizedBox(width: 4),
            Text('Autorizado', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: activeColor)),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.remove_circle_outline_rounded, size: 14, color: Color(0xFF94A3B8)),
            SizedBox(width: 4),
            Text('Denegado', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
          ],
        ),
      );
    }
  }
}
