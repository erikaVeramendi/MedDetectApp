import 'dart:convert';

enum ConsultationStatus {
  draft,
  inProgress,
  pendingReview,
  finalized;

  String get displayName {
    switch (this) {
      case ConsultationStatus.draft:
        return 'Borrador';
      case ConsultationStatus.inProgress:
        return 'En curso';
      case ConsultationStatus.pendingReview:
        return 'Pendiente de revisión';
      case ConsultationStatus.finalized:
        return 'Finalizada';
    }
  }

  String get backendValue {
    switch (this) {
      case ConsultationStatus.draft:
        return 'draft';
      case ConsultationStatus.inProgress:
        return 'in_progress';
      case ConsultationStatus.pendingReview:
        return 'pending_review';
      case ConsultationStatus.finalized:
        return 'finalized';
    }
  }

  static ConsultationStatus fromString(String val) {
    switch (val.toLowerCase()) {
      case 'in_progress':
      case 'in-progress':
      case 'inprogress':
        return ConsultationStatus.inProgress;
      case 'pending_review':
      case 'pending-review':
      case 'pendingreview':
        return ConsultationStatus.pendingReview;
      case 'finalized':
      case 'closed':
        return ConsultationStatus.finalized;
      case 'draft':
      default:
        return ConsultationStatus.draft;
    }
  }
}

class RespiratorySymptom {
  final String code;
  final String name;
  final String severity; // 'mild', 'moderate', 'severe'
  final int daysOfEvolution;

  const RespiratorySymptom({
    required this.code,
    required this.name,
    this.severity = 'moderate',
    this.daysOfEvolution = 3,
  });

  factory RespiratorySymptom.fromJson(Map<String, dynamic> json) {
    return RespiratorySymptom(
      code: json['code'] as String? ?? 'SYMP_00',
      name: json['name'] as String? ?? '',
      severity: json['severity'] as String? ?? 'moderate',
      daysOfEvolution: (json['daysOfEvolution'] as num?)?.toInt() ?? 3,
    );
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
        'severity': severity,
        'daysOfEvolution': daysOfEvolution,
      };
}

class ConsultationModel {
  final String id;
  final String patientId;
  final String patientName;
  final String doctorId;
  final String doctorName;
  final DateTime dateTime;
  final ConsultationStatus status;
  final String chiefComplaint;
  final List<RespiratorySymptom> symptoms;
  final String? clinicalHistoryNotes;
  final double? temperature;
  final int? oxygenSaturation;
  final int? heartRate;
  final int? respiratoryRate;
  final String physicalExamination;
  final bool requiresXRay;
  final String? studyId;
  final String clinicalImpression;
  final String plan;
  final bool isConfirmedByDoctor;
  final DateTime? finalizedAt;

  const ConsultationModel({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.doctorId,
    required this.doctorName,
    required this.dateTime,
    this.status = ConsultationStatus.draft,
    required this.chiefComplaint,
    required this.symptoms,
    this.clinicalHistoryNotes,
    this.temperature,
    this.oxygenSaturation,
    this.heartRate,
    this.respiratoryRate,
    required this.physicalExamination,
    this.requiresXRay = false,
    this.studyId,
    required this.clinicalImpression,
    required this.plan,
    this.isConfirmedByDoctor = false,
    this.finalizedAt,
  });

  /// Validación estricta para evitar finalizar consultas incompletas
  List<String> get missingMandatoryFields {
    final errors = <String>[];
    if (chiefComplaint.trim().isEmpty) errors.add('Motivo de consulta');
    if (symptoms.isEmpty) errors.add('Al menos un síntoma evaluado');
    if (physicalExamination.trim().isEmpty) errors.add('Observaciones / Hallazgos físicos');
    if (clinicalImpression.trim().isEmpty) errors.add('Evaluación e interpretación profesional');
    if (plan.trim().isEmpty) errors.add('Plan terapéutico e indicaciones');
    if (!isConfirmedByDoctor) errors.add('Convalidación y firma médica explícita');
    return errors;
  }

  bool get canBeFinalized => missingMandatoryFields.isEmpty;

  String get symptomHistory =>
      (clinicalHistoryNotes != null && clinicalHistoryNotes!.trim().isNotEmpty)
          ? clinicalHistoryNotes!
          : chiefComplaint;

  int? get dyspneaGrade => symptoms.isNotEmpty ? 1 : 0;

  String get treatmentPlan => plan;

  factory ConsultationModel.fromJson(Map<String, dynamic> json) {
    List<RespiratorySymptom> parsedSymptoms = [];
    final rawSymptoms = json['respiratory_symptoms'];
    if (rawSymptoms is String && rawSymptoms.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawSymptoms);
        if (decoded is List) {
          parsedSymptoms = decoded
              .map((e) => RespiratorySymptom.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      } catch (_) {}
    }

    return ConsultationModel(
      id: json['id'] as String,
      patientId: json['patient_id'] as String? ?? '',
      patientName: json['patient_name'] as String? ?? 'Paciente Clínico',
      doctorId: json['doctor_id'] as String? ?? 'usr_doc_001',
      doctorName: json['doctor_name'] as String? ?? 'Dra. Camila Valenzuela',
      dateTime: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      status: ConsultationStatus.fromString(json['status'] as String? ?? 'draft'),
      chiefComplaint: json['chief_complaint'] as String? ?? '',
      symptoms: parsedSymptoms,
      clinicalHistoryNotes: json['clinical_history_notes'] as String?,
      temperature: (json['temperature'] as num?)?.toDouble(),
      oxygenSaturation: (json['oxygen_saturation'] as num?)?.toInt(),
      heartRate: (json['heart_rate'] as num?)?.toInt(),
      respiratoryRate: (json['respiratory_rate'] as num?)?.toInt(),
      physicalExamination: json['physical_exam'] as String? ?? '',
      requiresXRay: json['requires_xray'] as bool? ?? false,
      studyId: json['study_id'] as String?,
      clinicalImpression: json['clinical_impression'] as String? ?? '',
      plan: json['treatment_plan'] as String? ?? '',
      isConfirmedByDoctor: json['is_confirmed_by_doctor'] as bool? ?? false,
      finalizedAt: json['finalized_at'] != null
          ? DateTime.tryParse(json['finalized_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'patient_id': patientId,
      'patient_name': patientName,
      'doctor_id': doctorId,
      'doctor_name': doctorName,
      'status': status.backendValue,
      'chief_complaint': chiefComplaint,
      'respiratory_symptoms': jsonEncode(symptoms.map((s) => s.toJson()).toList()),
      'clinical_history_notes': clinicalHistoryNotes,
      'temperature': temperature,
      'oxygen_saturation': oxygenSaturation,
      'heart_rate': heartRate,
      'respiratory_rate': respiratoryRate,
      'physical_exam': physicalExamination,
      'requires_xray': requiresXRay,
      'study_id': studyId,
      'clinical_impression': clinicalImpression,
      'treatment_plan': plan,
      'is_confirmed_by_doctor': isConfirmedByDoctor,
      'finalized_at': finalizedAt?.toIso8601String(),
    };
  }
}
