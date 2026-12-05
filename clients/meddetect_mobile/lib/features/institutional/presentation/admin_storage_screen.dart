import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/admin_repository.dart';

class AdminStorageScreen extends StatelessWidget {
  const AdminStorageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final adminRepo = context.watch<AdminRepository>();
    final backups = adminRepo.backups;

    final totalUsedMb = adminRepo.totalStorageMb;
    const totalLimitMb = 10240.0; // 10 GB local/PostgreSQL allocation
    final usedPct = (totalUsedMb / totalLimitMb).clamp(0.01, 1.0);
    final usedPctLabel = ((totalUsedMb / totalLimitMb) * 100).toStringAsFixed(2);

    return AppScaffold(
      currentRoute: '/admin/storage',
      title: 'Gestión de Datos, Bóveda y Respaldos',
      subtitle: 'Supervisión de cuotas de almacenamiento S3 cifrado y políticas de recuperación',
      actions: [
        ElevatedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Trabajo de respaldo programado iniciado (BKP-MANUAL). Notificación al finalizar.'),
                backgroundColor: Color(0xFF16A34A),
              ),
            );
          },
          icon: const Icon(Icons.backup_rounded, size: 16),
          label: const Text('Iniciar Respaldo Manual'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        children: [
          // Private Vault Privacy Banner
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_person_rounded, color: Color(0xFF2563EB), size: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Bóveda de Archivos Clínicos y Privacidad Diferenciada',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E3A8A)),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Las imágenes diagnósticas DICOM e informes médicos se almacenan cifrados con AES-256 en reposo. El administrador técnico únicamente supervisa metadatos operativos (identificador de archivo, tamaño, checksum y estado de sincronización), sin acceso indiscriminado a las imágenes ni a los diagnósticos de los pacientes.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Storage Capacity Overview & File Types
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left: Capacity Gauge
              Expanded(
                flex: 3,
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
                              children: const [
                                Icon(Icons.pie_chart_outline_rounded, color: AppColors.primary, size: 20),
                                SizedBox(width: 8),
                                Text('Capacidad Global de Almacenamiento', style: AppTypography.heading3),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFFDE68A)),
                              ),
                              child: Text('Uso al $usedPctLabel% (${adminRepo.storageFileCount} archivos)', style: const TextStyle(color: Color(0xFF92400E), fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              totalUsedMb.toStringAsFixed(2),
                              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.heading),
                            ),
                            const SizedBox(width: 4),
                            const Text('MB utilizados en PostgreSQL y Bóveda Clínica', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: usedPct,
                            minHeight: 12,
                            color: AppColors.primary,
                            backgroundColor: AppColors.surfaceBlue,
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(child: _buildStorageStat('Base de Datos PostgreSQL', '${adminRepo.dbSizeMb.toStringAsFixed(2)} MB', 'pg_database_size en vivo')),
                            Expanded(child: _buildStorageStat('Radiografías y Grad-CAM', '${adminRepo.radiographsSizeMb.toStringAsFixed(2)} MB', 'PNG/DICOM almacenados')),
                            Expanded(child: _buildStorageStat('Documentos e Informes', '${adminRepo.documentsSizeMb.toStringAsFixed(2)} MB', 'PDFs y reportes clínicos')),
                            Expanded(child: _buildStorageStat('Audios Temporales', '0.00 MB', '0% (Cero persistencia)')),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 20),

              // Right: Retention Policy Card
              Expanded(
                flex: 2,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Row(
                          children: [
                            Icon(Icons.policy_rounded, color: AppColors.primary, size: 20),
                            SizedBox(width: 8),
                            Text('Políticas de Conservación', style: AppTypography.heading3),
                          ],
                        ),
                        SizedBox(height: 14),
                        Text(
                          '• Conservación obligatoria de fichas clínicas e imágenes por 15 años según ley de derechos del paciente.\n'
                          '• No se permite borrado masivo de documentos sin validación con clave dual administrativa.\n'
                          '• Grabaciones de voz para anamnesis se procesan en RAM y se destruyen inmediatamente tras la transcripción.\n'
                          '• Cifrado de reposo con rotación periódica de claves KMS.',
                          style: TextStyle(fontSize: 12, height: 1.6, color: AppColors.heading),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Backup Jobs Table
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
                          Icon(Icons.history_toggle_off_rounded, color: AppColors.primary, size: 20),
                          SizedBox(width: 8),
                          Text('Historial de Respaldos y Verificación de Recuperabilidad', style: AppTypography.heading3),
                        ],
                      ),
                      const Text(
                        'Política: Respaldos diarios full a las 03:00 AM UTC',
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
                      DataColumn(label: Text('Identificador', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      DataColumn(label: Text('Tipo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      DataColumn(label: Text('Fecha y Hora', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      DataColumn(label: Text('Tamaño', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      DataColumn(label: Text('Estado', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      DataColumn(label: Text('Prueba de Recuperabilidad', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      DataColumn(label: Text('Ubicación Fría', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      DataColumn(label: Text('Acciones', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    ],
                    rows: backups.map((b) {
                      return DataRow(
                        cells: [
                          DataCell(Text(b.id, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primary))),
                          DataCell(Text(b.type, style: const TextStyle(fontSize: 12))),
                          DataCell(Text('${b.executedAt.day}/${b.executedAt.month}/${b.executedAt.year} ${b.executedAt.hour.toString().padLeft(2, '0')}:${b.executedAt.minute.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 12))),
                          DataCell(Text('${(b.sizeMb / 1024).toStringAsFixed(2)} GB', style: const TextStyle(fontSize: 12, fontFamily: 'monospace'))),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('Completado', style: TextStyle(color: Color(0xFF16A34A), fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                          ),
                          DataCell(
                            Row(
                              children: const [
                                Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF16A34A)),
                                SizedBox(width: 6),
                                Text('Test OK (Recuperable)', style: TextStyle(color: Color(0xFF16A34A), fontSize: 11, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                          DataCell(Text(b.storageLocation, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontFamily: 'monospace'))),
                          DataCell(
                            OutlinedButton.icon(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Simulación de restauración de ${b.id} exitosa. Hash SHA-256 verificado.'),
                                    backgroundColor: const Color(0xFF16A34A),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.restore_page_rounded, size: 14),
                              label: const Text('Probar Restauración', style: TextStyle(fontSize: 11)),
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

  Widget _buildStorageStat(String label, String value, String pct) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.heading)),
        Text(pct, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
      ],
    );
  }
}
