import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/admin_repository.dart';
import '../domain/institutional_model.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  String _selectedRoleFilter = 'Todos';
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final adminRepo = context.watch<AdminRepository>();
    final allUsers = adminRepo.users;

    final filteredUsers = allUsers.where((u) {
      final matchesRole = _selectedRoleFilter == 'Todos' ||
          (_selectedRoleFilter == 'Médicos' && u.role == 'doctor') ||
          (_selectedRoleFilter == 'Administradores' && u.role == 'admin') ||
          (_selectedRoleFilter == 'Laboratorio' && u.role == 'laboratory');

      final matchesQuery = _searchQuery.isEmpty ||
          u.fullName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          u.email.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          u.id.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          u.institution.toLowerCase().contains(_searchQuery.toLowerCase());

      return matchesRole && matchesQuery;
    }).toList();

    return AppScaffold(
      currentRoute: '/admin/users',
      title: 'Gestión de Cuentas y Control de Accesos',
      subtitle: 'Administración de credenciales, roles y ciclo de vida de usuarios institucionales',
      actions: [
        ElevatedButton.icon(
          onPressed: () => _showCreateUserDialog(context, adminRepo),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
          label: const Text('Registrar Nuevo Usuario'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // Security Notice Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_rounded, color: Color(0xFF2563EB), size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Política de Seguridad y Principio de Privilegio Mínimo',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E3A8A)),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Las cuentas se activan mediante enlace de acceso seguro de un solo uso. No se comparten contraseñas en texto claro. La suspensión de una cuenta revoca sus sesiones de inmediato conservando intacta la trazabilidad de sus registros clínicos y de laboratorio.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Search and Filters Bar
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search_rounded, size: 20),
                        hintText: 'Buscar por nombre, correo, código institucional o centro médico...',
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedRoleFilter,
                        items: const [
                          DropdownMenuItem(value: 'Todos', child: Text('Todos los Roles')),
                          DropdownMenuItem(value: 'Médicos', child: Text('Médicos')),
                          DropdownMenuItem(value: 'Laboratorio', child: Text('Personal de Laboratorio')),
                          DropdownMenuItem(value: 'Administradores', child: Text('Administradores')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedRoleFilter = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // User Table Card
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
                        children: [
                          const Icon(Icons.people_outline_rounded, color: AppColors.primary, size: 20),
                          const SizedBox(width: 8),
                          Text('Directorio de Cuentas (${filteredUsers.length})', style: AppTypography.heading3),
                        ],
                      ),
                      Text(
                        'Total registradas: ${allUsers.length}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),

                if (filteredUsers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: Text('No se encontraron cuentas con los filtros seleccionados.'),
                    ),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                      columnSpacing: 24,
                      columns: const [
                        DataColumn(label: Text('Identificador', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Usuario y Correo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Rol Asignado', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Institución y Área', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Estado', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Último Acceso', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Acciones', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      ],
                      rows: filteredUsers.map((u) {
                        return DataRow(
                          cells: [
                            DataCell(
                              Text(
                                u.id,
                                style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primary),
                              ),
                            ),
                            DataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(u.fullName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.heading)),
                                  Text(u.email, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            DataCell(
                              _buildRoleBadge(u.role),
                            ),
                            DataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(u.institution, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                                  Text(u.department, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: u.statusBgColor,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: u.statusColor.withValues(alpha: 0.3)),
                                ),
                                child: Text(
                                  u.status,
                                  style: TextStyle(
                                    color: u.statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                u.lastAccess != null
                                    ? '${u.lastAccess!.day}/${u.lastAccess!.month}/${u.lastAccess!.year} ${u.lastAccess!.hour.toString().padLeft(2, '0')}:${u.lastAccess!.minute.toString().padLeft(2, '0')}'
                                    : 'Sin registros',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
                                    tooltip: 'Ver Ficha Administrativa',
                                    onPressed: () => _showUserDetailsDialog(context, u),
                                  ),
                                  if (u.status == 'Activo')
                                    IconButton(
                                      icon: const Icon(Icons.pause_circle_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                                      tooltip: 'Suspender Acceso',
                                      onPressed: () => _showSuspendUserDialog(context, adminRepo, u),
                                    )
                                  else if (u.status == 'Suspendido')
                                    IconButton(
                                      icon: const Icon(Icons.play_circle_outline_rounded, size: 18, color: Color(0xFF16A34A)),
                                      tooltip: 'Reactivar Acceso',
                                      onPressed: () => _confirmReactivateUser(context, adminRepo, u),
                                    ),
                                ],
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

  Widget _buildRoleBadge(String role) {
    Color color;
    Color bg;
    String label;
    IconData icon;

    switch (role) {
      case 'doctor':
        color = const Color(0xFF2563EB);
        bg = const Color(0xFFEFF6FF);
        label = 'Médico';
        icon = Icons.medical_services_rounded;
        break;
      case 'laboratory':
        color = const Color(0xFF0D9488);
        bg = const Color(0xFFF0FDFA);
        label = 'Personal de Laboratorio';
        icon = Icons.biotech_rounded;
        break;
      case 'admin':
        color = const Color(0xFF7C3AED);
        bg = const Color(0xFFF5F3FF);
        label = 'Administrador';
        icon = Icons.shield_rounded;
        break;
      default:
        color = AppColors.textSecondary;
        bg = AppColors.surfaceBlue;
        label = role;
        icon = Icons.person;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  void _showUserDetailsDialog(BuildContext context, AdminUserItem user) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.badge_rounded, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Ficha de Usuario • ${user.fullName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('Identificador', user.id),
                _buildInfoRow('Correo', user.email),
                _buildInfoRow('Rol Autorizado', user.roleDisplayName),
                _buildInfoRow('Institución', user.institution),
                _buildInfoRow('Área / Servicio', user.department),
                _buildInfoRow('Estado', user.status),
                _buildInfoRow(
                  'Fecha de Registro',
                  '${user.registeredAt.day}/${user.registeredAt.month}/${user.registeredAt.year}',
                ),
                if (user.suspensionReason != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Motivo de Suspensión Registrado:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF991B1B))),
                          const SizedBox(height: 2),
                          Text(user.suspensionReason!, style: const TextStyle(fontSize: 12, color: Color(0xFF7F1D1D))),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.heading)),
          ),
        ],
      ),
    );
  }

  void _showCreateUserDialog(BuildContext context, AdminRepository repo) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final deptCtrl = TextEditingController();
    String selectedRole = 'doctor';
    String selectedInst = repo.institutions.isNotEmpty ? repo.institutions.first.name : 'Hospital Clínico Central';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Row(
                children: const [
                  Icon(Icons.person_add_alt_1_rounded, color: AppColors.primary),
                  SizedBox(width: 10),
                  Text('Registrar Cuenta Autorizada', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: 520,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Flujo seguro: El usuario recibirá un enlace con token criptográfico de un solo uso para configurar su acceso. No se admiten contraseñas en texto claro.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nombre y Apellidos *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingrese el nombre completo' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: emailCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Correo Electrónico Institucional *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (v) {
                            if (v == null || !v.contains('@')) return 'Ingrese un correo institucional válido';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: selectedRole,
                          decoration: const InputDecoration(
                            labelText: 'Rol Permitido *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'doctor', child: Text('Médico Especialista (Atención clínica)')),
                            DropdownMenuItem(value: 'laboratory', child: Text('Personal de Laboratorio (Resultados y validación)')),
                            DropdownMenuItem(value: 'admin', child: Text('Administrador Institucional (Supervisión y gobierno)')),
                          ],
                          onChanged: (v) {
                            if (v != null) setDialogState(() => selectedRole = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: selectedInst,
                          decoration: const InputDecoration(
                            labelText: 'Institución Asociada *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: repo.institutions.map((i) {
                            return DropdownMenuItem(value: i.name, child: Text(i.name));
                          }).toList(),
                          onChanged: (v) {
                            if (v != null) setDialogState(() => selectedInst = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: deptCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Servicio / Área Clínica *',
                            hintText: 'Ej. Neumología, Urgencias, Microbiología',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingrese el área o departamento' : null,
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
                ElevatedButton.icon(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      repo.createUser(
                        fullName: nameCtrl.text.trim(),
                        email: emailCtrl.text.trim(),
                        role: selectedRole,
                        institution: selectedInst,
                        department: deptCtrl.text.trim(),
                      );
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Invitación segura generada para ${nameCtrl.text.trim()}. Evento registrado en auditoría.'),
                          backgroundColor: const Color(0xFF16A34A),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.send_rounded, size: 16),
                  label: const Text('Crear y Enviar Invitación'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showSuspendUserDialog(BuildContext context, AdminRepository repo, AdminUserItem user) {
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: const [
              Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626)),
              SizedBox(width: 10),
              Text('Suspender Cuenta de Usuario', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '¿Confirma la suspensión de la cuenta de ${user.fullName} (${user.email})?',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 8),
                const Text(
                  'El usuario perderá de inmediato el acceso a la plataforma y sus sesiones activas serán revocadas. Sus registros históricos y trazabilidad permanecerán intactos.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Motivo formal de suspensión (Auditable) *',
                    hintText: 'Ej. Fin de rotación, cese contractual, proceso disciplinario...',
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
                final reason = reasonCtrl.text.trim().isEmpty ? 'Suspensión administrativa por política de seguridad' : reasonCtrl.text.trim();
                repo.suspendUser(user.id, reason);
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Cuenta ${user.fullName} suspendida. Sesiones revocadas.'),
                    backgroundColor: const Color(0xFFDC2626),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              child: const Text('Confirmar Suspensión'),
            ),
          ],
        );
      },
    );
  }

  void _confirmReactivateUser(BuildContext context, AdminRepository repo, AdminUserItem user) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: const [
              Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A)),
              SizedBox(width: 10),
              Text('Reactivar Acceso', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            '¿Desea reactivar el acceso para ${user.fullName}? El usuario podrá volver a iniciar sesión con sus credenciales autorizadas.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                repo.reactivateUser(user.id);
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Cuenta de ${user.fullName} reactivada.'),
                    backgroundColor: const Color(0xFF16A34A),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
              ),
              child: const Text('Reactivar Cuenta'),
            ),
          ],
        );
      },
    );
  }
}
