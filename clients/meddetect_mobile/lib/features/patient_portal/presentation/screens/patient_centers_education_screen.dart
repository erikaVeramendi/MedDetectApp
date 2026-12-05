import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/speech_service.dart';
import '../../../catalog/data/catalog_repository.dart';
import '../layout/patient_scaffold.dart';

class PatientCentersEducationScreen extends StatefulWidget {
  const PatientCentersEducationScreen({super.key});

  @override
  State<PatientCentersEducationScreen> createState() => _PatientCentersEducationScreenState();
}

class _PatientCentersEducationScreenState extends State<PatientCentersEducationScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  bool _onlyEmergency = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CatalogRepository>().syncCatalogs();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogRepository>();
    final q = _searchQuery.trim().toLowerCase();

    final centers = catalog.centers.where((c) {
      if (_onlyEmergency && !c.hasEmergency) return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.city.toLowerCase().contains(q) ||
          c.specialties.any((s) => s.toLowerCase().contains(q));
    }).toList();

    final articles = catalog.articles.where((a) {
      if (q.isEmpty) return true;
      return a.title.toLowerCase().contains(q) ||
          a.summary.toLowerCase().contains(q) ||
          a.topic.toLowerCase().contains(q);
    }).toList();

    return PatientScaffold(
      currentRoute: '/patient/centers',
      title: 'Centros y Educación',
      subtitle: 'Establecimientos de salud y guía de cuidado respiratorio',
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Buscar centro médico, zona, asma, EPOC, inhalador...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 8),
                TabBar(
                  controller: _tabController,
                  labelColor: const Color(0xFF0D9488),
                  unselectedLabelColor: const Color(0xFF64748B),
                  indicatorColor: const Color(0xFF0D9488),
                  tabs: const [
                    Tab(icon: Icon(Icons.local_hospital_rounded, size: 18), text: 'Centros de Salud'),
                    Tab(icon: Icon(Icons.menu_book_rounded, size: 18), text: 'Educación Respiratoria'),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Establecimientos de salud
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        FilterChip(
                          label: const Text('Solo Urgencias 24/7'),
                          selected: _onlyEmergency,
                          onSelected: (v) => setState(() => _onlyEmergency = v),
                        ),
                        const Spacer(),
                        const Text(
                          'Emergencias SAMU: 131',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFDC2626)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...centers.map(
                      (c) => Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    c.name,
                                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Escuchar información del establecimiento',
                                  onPressed: () {
                                    SpeechService.instance.speakAvatar(
                                      '${c.name}. Ubicado en ${c.address}. Horario: ${c.hours}. Teléfono: ${c.phone}.',
                                    );
                                  },
                                  icon: const Icon(Icons.volume_up_rounded, color: Color(0xFF0D9488)),
                                ),
                              ],
                            ),
                            Text(c.type, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0D9488))),
                            const SizedBox(height: 6),
                            Text('Dirección: ${c.address} (${c.city})', style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155))),
                            Text('Horario: ${c.hours}', style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569))),
                            Text('Teléfono: ${c.phone}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (c.hasEmergency)
                                  _badge('Urgencia 24h', const Color(0xFFDC2626)),
                                if (c.hasXray)
                                  _badge('Rayos X Tórax', const Color(0xFF0284C7)),
                                if (c.hasSpirometry)
                                  _badge('Espirometría', const Color(0xFF0D9488)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                // Tab 2: Información educativa sobre enfermedades respiratorias
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: articles
                      .map(
                        (art) => Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      art.title,
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Escuchar guía educativa en voz alta',
                                    onPressed: () {
                                      SpeechService.instance.speakAvatar(
                                        '${art.title}. ${art.summary} Puntos clave: ${art.keyPoints.join(" ")}',
                                      );
                                    },
                                    icon: const Icon(Icons.volume_up_rounded, color: Color(0xFF0D9488)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(art.summary, style: const TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.4)),
                              const SizedBox(height: 10),
                              const Text(
                                'Recomendaciones prácticas:',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F766E)),
                              ),
                              const SizedBox(height: 4),
                              ...art.keyPoints.map(
                                (kp) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text('• $kp', style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155))),
                                ),
                              ),
                              if (art.warningSigns.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF2F2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Signos de alarma:',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF991B1B)),
                                      ),
                                      ...art.warningSigns.map(
                                        (w) => Text('• $w', style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B))),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}
