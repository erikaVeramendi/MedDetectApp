class ClinicalAlertItem {
  final String id;
  final String patientName;
  final String patientRut;
  final String message;
  final String urgency; // 'critical', 'warning', 'info'
  final DateTime timestamp;

  const ClinicalAlertItem({
    required this.id,
    required this.patientName,
    required this.patientRut,
    required this.message,
    required this.urgency,
    required this.timestamp,
  });
}

class PendingAiValidationItem {
  final String id;
  final String patientName;
  final String studyType;
  final String suspectedPathology;
  final double aiConfidence;
  final DateTime uploadedAt;

  const PendingAiValidationItem({
    required this.id,
    required this.patientName,
    required this.studyType,
    required this.suspectedPathology,
    required this.aiConfidence,
    required this.uploadedAt,
  });
}

class DashboardSummaryModel {
  final int totalPatientsToday;
  final int pendingAiValidations;
  final int activeFollowUps;
  final int criticalAlerts;
  final List<ClinicalAlertItem> alerts;
  final List<PendingAiValidationItem> pendingValidations;

  const DashboardSummaryModel({
    required this.totalPatientsToday,
    required this.pendingAiValidations,
    required this.activeFollowUps,
    required this.criticalAlerts,
    required this.alerts,
    required this.pendingValidations,
  });
}
