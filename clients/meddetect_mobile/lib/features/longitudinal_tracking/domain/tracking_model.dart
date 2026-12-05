class LongitudinalMilestone {
  final String id;
  final String title;
  final String description;
  final DateTime date;
  final String type; // 'consultation', 'xray', 'ai_analysis', 'control'
  final String? clinicalStatus; // 'deterioro', 'estable', 'mejoria'

  const LongitudinalMilestone({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.type,
    this.clinicalStatus,
  });
}
