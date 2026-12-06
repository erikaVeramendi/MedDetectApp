import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/mobile_ui_kit.dart';
import '../data/patient_repository.dart';
import '../domain/patient_model.dart';

class PatientListScreen extends StatefulWidget {
  const PatientListScreen({super.key});

  @override
  State<PatientListScreen> createState() => _PatientListScreenState();
}

class _PatientListScreenState extends State<PatientListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<PatientModel> _patients = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPatients() async {
    final list = await PatientRepository.instance.getPatients();
    if (!mounted) return;
    setState(() {
      _patients = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = _patients.where((p) {
      if (q.isEmpty) return true;
      return p.fullName.toLowerCase().contains(q) ||
          p.medicalRecordNumber.toLowerCase().contains(q) ||
          p.nationalId.toLowerCase().contains(q);
    }).toList();

    return AppScaffold(
      currentRoute: '/patients',
      title: 'Pacientes',
      body: Column(
        children: [
          Container(
            color: MobileColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, RUT o ficha...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: MobileColors.canvas,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: MobileColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: MobileColors.border),
                ),
              ),
            ),
          ),
          const Divider(height: 1, color: MobileColors.border),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadPatients,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(16),
                          children: const [
                            EmptyBox(
                              icon: Icons.person_search_outlined,
                              title: 'Sin coincidencias',
                              subtitle: 'No se encontraron pacientes con ese criterio.',
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                          itemCount: filtered.length,
                          itemBuilder: (context, idx) {
                            final p = filtered[idx];
                            final isAlert = p.trackingStatus.toLowerCase().contains('alerta');
                            return CleanCard(
                              margin: const EdgeInsets.only(bottom: 10),
                              onTap: () => context.go('/patients/${p.id}'),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: isAlert ? MobileColors.dangerSoft : MobileColors.primarySoft,
                                    child: Text(
                                      p.firstName.isNotEmpty ? p.firstName[0].toUpperCase() : 'P',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: isAlert ? MobileColors.danger : MobileColors.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: MobileColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${p.age} años • ${p.medicalRecordNumber}',
                                          style: const TextStyle(fontSize: 12, color: MobileColors.inkSecondary),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          p.trackingStatus,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isAlert ? MobileColors.danger : MobileColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right_rounded, color: MobileColors.inkMuted),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
