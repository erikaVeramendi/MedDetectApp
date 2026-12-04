import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/patient_portal_repository.dart';
import '../../domain/patient_portal_models.dart';
import '../layout/patient_scaffold.dart';

class PatientHealthScreen extends StatelessWidget {
  const PatientHealthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<PatientPortalRepository>();
    final healthItems = repo.healthItems;

    return PatientScaffold(
      currentRoute: '/patient/health',
      title: 'Mi Salud',
      subtitle: 'Tus diagnósticos, alergias y medicamentos vigentes',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Informative Legend of Provenance (Amigable y compacta)
            _buildProvenanceLegendCard(context),

            const SizedBox(height: 20),

            // Health Cards by Categories
            _buildCategorySection(
              context,
              categoryName: 'Diagnósticos respiratorios',
              icon: Icons.air_rounded,
              color: const Color(0xFF0D9488),
              items: healthItems.where((h) => h.category == 'Condición Respiratoria').toList(),
            ),

            const SizedBox(height: 20),

            _buildCategorySection(
              context,
              categoryName: 'Alergias registradas',
              icon: Icons.warning_amber_rounded,
              color: const Color(0xFFD97706),
              items: healthItems.where((h) => h.category.contains('Alergia')).toList(),
            ),

            const SizedBox(height: 20),

            _buildCategorySection(
              context,
              categoryName: 'Capacidad pulmonar',
              icon: Icons.speed_rounded,
              color: const Color(0xFF2563EB),
              items: healthItems.where((h) => h.category == 'Capacidad Pulmonar').toList(),
            ),

            const SizedBox(height: 20),

            _buildCategorySection(
              context,
              categoryName: 'Medicamentos vigentes',
              icon: Icons.medication_liquid_rounded,
              color: const Color(0xFF7C3AED),
              items: healthItems.where((h) => h.category == 'Fármacos e Indicaciones').toList(),
            ),

            const SizedBox(height: 20),

            _buildCategorySection(
              context,
              categoryName: 'Vacunación al día',
              icon: Icons.vaccines_rounded,
              color: const Color(0xFF059669),
              items: healthItems.where((h) => h.category == 'Vacunación Respiratoria').toList(),
            ),

            const SizedBox(height: 24),

            // Ethical Notice about Internal Notes
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: const [
                  Icon(Icons.shield_outlined, color: Color(0xFF0D9488), size: 18),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Toda tu información médica está validada por tu médico tratante. Los estudios que aún no cuentan con informe aparecen como "Sin información registrada".',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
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

  Widget _buildProvenanceLegendCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified_rounded, size: 18, color: Color(0xFF0D9488)),
          const SizedBox(width: 8),
          const Text(
            'Origen de los datos:',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _buildLegendTag(DataProvenance.registeredByDoctor),
                _buildLegendTag(DataProvenance.validatedByLab),
                _buildLegendTag(DataProvenance.declaredByPatient),
                _buildLegendTag(DataProvenance.aiGenerated),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendTag(DataProvenance prov) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: prov.badgeColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: prov.badgeColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: prov.badgeColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            prov.label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: prov.badgeColor),
          ),
        ],
      ),
    );
  }

  Widget _buildCategorySection(
    BuildContext context, {
    required String categoryName,
    required IconData icon,
    required Color color,
    required List<PatientHealthItem> items,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                categoryName,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (items.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text('Sin información registrada en esta categoría.', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
            )
          else
            ...items.map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: item.provenance.badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: item.provenance.badgeColor.withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            item.provenance.label,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: item.provenance.badgeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.value,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0D9488)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.details,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.35),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.person_pin_circle_outlined, size: 14, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 4),
                        Text(
                          '${item.authorName} • Registrado el ${item.date.day}/${item.date.month}/${item.date.year}',
                          style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
