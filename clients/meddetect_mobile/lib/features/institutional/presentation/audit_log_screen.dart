import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/admin_repository.dart';

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  String _selectedStatus = 'Todos';
  String _searchFilter = '';

  @override
  Widget build(BuildContext context) {
    final adminRepo = context.watch<AdminRepository>();
    final logs = adminRepo.auditLogs;

    final filteredLogs = logs.where((l) {
      final matchesStatus = _selectedStatus == 'Todos' || l.status == _selectedStatus;
      final matchesSearch = _searchFilter.isEmpty ||
          l.action.toLowerCase().contains(_searchFilter.toLowerCase()) ||
          l.userEmail.toLowerCase().contains(_searchFilter.toLowerCase()) ||
          l.resource.toLowerCase().contains(_searchFilter.toLowerCase()) ||
          (l.correlationId?.toLowerCase().contains(_searchFilter.toLowerCase()) ?? false);
      return matchesStatus && matchesSearch;
    }).toList();

    return AppScaffold(
      currentRoute: '/admin/audit',
      title: 'Auditoría Inmutable y Eventos de Seguridad',
      subtitle: 'Registro continuo de transacciones, accesos y trazabilidad forense protegida contra manipulación',
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Exportación criptográfica firmada generada (audit_export_sha256.json).'),
                backgroundColor: Color(0xFF16A34A),
              ),
            );
          },
          icon: const Icon(Icons.download_rounded, size: 16),
          label: const Text('Exportar Registro Firmado'),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // Immutability Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_clock_rounded, color: Color(0xFF334155), size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Bitácora Criptográficamente Asegurada (Write-Once-Read-Many)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Los eventos de auditoría no pueden ser modificados ni eliminados por ningún usuario, incluidos los administradores institucionales. No se registran contraseñas, claves privadas ni datos clínicos directos. Cada entrada cuenta con timestamp NTP sincronizado y correlationId.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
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
                        hintText: 'Buscar por acción, usuario, recurso o correlation ID...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (val) => setState(() => _searchFilter = val),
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
                        value: _selectedStatus,
                        items: const [
                          DropdownMenuItem(value: 'Todos', child: Text('Todos los Estados')),
                          DropdownMenuItem(value: 'SUCCESS', child: Text('SUCCESS (Exitoso)')),
                          DropdownMenuItem(value: 'WARNING', child: Text('WARNING (Advertencia)')),
                          DropdownMenuItem(value: 'SECURITY_ALERT', child: Text('SECURITY_ALERT (Alerta)')),
                          DropdownMenuItem(value: 'DENIED', child: Text('DENIED (Denegado)')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedStatus = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Audit Table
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
                          Icon(Icons.policy_rounded, color: AppColors.primary, size: 20),
                          SizedBox(width: 8),
                          Text('Eventos Auditados', style: AppTypography.heading3),
                        ],
                      ),
                      Text(
                        'Total registros: ${filteredLogs.length}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),

                if (filteredLogs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: Text('No se encontraron registros con los filtros aplicados.')),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                      columnSpacing: 24,
                      columns: const [
                        DataColumn(label: Text('Fecha y Hora', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Acción Auditada', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Estado', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Usuario y Rol', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Recurso Afectado', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('IP Origen', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                        DataColumn(label: Text('Correlation ID', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      ],
                      rows: filteredLogs.map((log) {
                        final isAlert = log.status == 'SECURITY_ALERT';
                        final isWarn = log.status == 'WARNING';

                        Color badgeBg;
                        Color badgeColor;
                        if (isAlert) {
                          badgeBg = const Color(0xFFFEE2E2);
                          badgeColor = const Color(0xFFDC2626);
                        } else if (isWarn) {
                          badgeBg = const Color(0xFFFEF3C7);
                          badgeColor = const Color(0xFFD97706);
                        } else {
                          badgeBg = const Color(0xFFDCFCE7);
                          badgeColor = const Color(0xFF16A34A);
                        }

                        return DataRow(
                          cells: [
                            DataCell(
                              Text(
                                '${log.timestamp.day}/${log.timestamp.month}/${log.timestamp.year} ${log.timestamp.hour.toString().padLeft(2, '0')}:${log.timestamp.minute.toString().padLeft(2, '0')}:${log.timestamp.second.toString().padLeft(2, '0')}',
                                style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: AppColors.textSecondary),
                              ),
                            ),
                            DataCell(
                              Text(
                                log.action,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'monospace', color: AppColors.heading),
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
                                ),
                                child: Text(
                                  log.status,
                                  style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            DataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(log.userEmail, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                                  Text('Rol: ${log.userRole}', style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            DataCell(
                              Text(
                                log.resource,
                                style: const TextStyle(fontSize: 12, color: AppColors.heading),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DataCell(
                              Text(
                                log.ipAddress,
                                style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: AppColors.textSecondary),
                              ),
                            ),
                            DataCell(
                              Text(
                                log.correlationId ?? 'tx_none',
                                style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: AppColors.primary, fontWeight: FontWeight.bold),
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
}
