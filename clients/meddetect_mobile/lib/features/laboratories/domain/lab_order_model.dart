import 'package:flutter/material.dart';

enum LabRequestPriority {
  normal,
  urgente;

  String get label => this == LabRequestPriority.urgente ? 'Prioritaria' : 'Normal';
  Color get color => this == LabRequestPriority.urgente ? const Color(0xFFDC2626) : const Color(0xFF2563EB);
  Color get bgColor => this == LabRequestPriority.urgente ? const Color(0xFFFEE2E2) : const Color(0xFFDBEAFE);
}

enum LabStudyStatus {
  recibido,
  aceptado,
  enProceso,
  pendienteValidacion,
  validado,
  entregado,
  observado,
  rechazado,
  cancelado,
  errorProcesamiento;

  String get label {
    switch (this) {
      case LabStudyStatus.recibido:
        return 'Recibido';
      case LabStudyStatus.aceptado:
        return 'Aceptado';
      case LabStudyStatus.enProceso:
        return 'En proceso';
      case LabStudyStatus.pendienteValidacion:
        return 'Por validar';
      case LabStudyStatus.validado:
        return 'Validado';
      case LabStudyStatus.entregado:
        return 'Entregado';
      case LabStudyStatus.observado:
        return 'Observado';
      case LabStudyStatus.rechazado:
        return 'Rechazado';
      case LabStudyStatus.cancelado:
        return 'Cancelado';
      case LabStudyStatus.errorProcesamiento:
        return 'Error proc.';
    }
  }

  Color get color {
    switch (this) {
      case LabStudyStatus.recibido:
        return const Color(0xFF475569);
      case LabStudyStatus.aceptado:
        return const Color(0xFF0284C7);
      case LabStudyStatus.enProceso:
        return const Color(0xFFD97706);
      case LabStudyStatus.pendienteValidacion:
        return const Color(0xFF7C3AED);
      case LabStudyStatus.validado:
        return const Color(0xFF16A34A);
      case LabStudyStatus.entregado:
        return const Color(0xFF0D9488);
      case LabStudyStatus.observado:
        return const Color(0xFFEA580C);
      case LabStudyStatus.rechazado:
      case LabStudyStatus.cancelado:
      case LabStudyStatus.errorProcesamiento:
        return const Color(0xFFDC2626);
    }
  }

  Color get bgColor {
    switch (this) {
      case LabStudyStatus.recibido:
        return const Color(0xFFF1F5F9);
      case LabStudyStatus.aceptado:
        return const Color(0xFFE0F2FE);
      case LabStudyStatus.enProceso:
        return const Color(0xFFFEF3C7);
      case LabStudyStatus.pendienteValidacion:
        return const Color(0xFFF3E8FF);
      case LabStudyStatus.validado:
        return const Color(0xFFDCFCE7);
      case LabStudyStatus.entregado:
        return const Color(0xFFCCFBF1);
      case LabStudyStatus.observado:
        return const Color(0xFFFFEDD5);
      case LabStudyStatus.rechazado:
      case LabStudyStatus.cancelado:
      case LabStudyStatus.errorProcesamiento:
        return const Color(0xFFFEE2E2);
    }
  }
}

class LabParameterItem {
  final String id;
  final String name;
  final String value;
  final String unit;
  final String referenceRange;
  final bool isNumeric;
  final bool isOutOfRange;
  final String observation;

  const LabParameterItem({
    required this.id,
    required this.name,
    required this.value,
    required this.unit,
    required this.referenceRange,
    this.isNumeric = true,
    this.isOutOfRange = false,
    this.observation = '',
  });

  LabParameterItem copyWith({
    String? id,
    String? name,
    String? value,
    String? unit,
    String? referenceRange,
    bool? isNumeric,
    bool? isOutOfRange,
    String? observation,
  }) {
    return LabParameterItem(
      id: id ?? this.id,
      name: name ?? this.name,
      value: value ?? this.value,
      unit: unit ?? this.unit,
      referenceRange: referenceRange ?? this.referenceRange,
      isNumeric: isNumeric ?? this.isNumeric,
      isOutOfRange: isOutOfRange ?? this.isOutOfRange,
      observation: observation ?? this.observation,
    );
  }
}

class LabDocumentItem {
  final String id;
  final String fileName;
  final String fileSize;
  final String format; // 'PDF', 'HL7', 'CSV'
  final DateTime uploadedAt;
  final String uploadedBy;
  final String status; // 'Aceptado', 'Pendiente de revisión', 'Rechazado'
  final String? rejectionReason;

  const LabDocumentItem({
    required this.id,
    required this.fileName,
    required this.fileSize,
    required this.format,
    required this.uploadedAt,
    required this.uploadedBy,
    required this.status,
    this.rejectionReason,
  });

  LabDocumentItem copyWith({
    String? id,
    String? fileName,
    String? fileSize,
    String? format,
    DateTime? uploadedAt,
    String? uploadedBy,
    String? status,
    String? rejectionReason,
  }) {
    return LabDocumentItem(
      id: id ?? this.id,
      fileName: fileName ?? this.fileName,
      fileSize: fileSize ?? this.fileSize,
      format: format ?? this.format,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      uploadedBy: uploadedBy ?? this.uploadedBy,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }
}

class LabValidationChecklist {
  final bool isPatientMatchVerified;
  final bool isRequiredParamsComplete;
  final bool areValuesAndUnitsCoherent;
  final bool isRefRangeAccurate;
  final bool isAttachedDocMatched;
  final bool isFormatValid;
  final bool areTechnicalNotesIncluded;

  const LabValidationChecklist({
    this.isPatientMatchVerified = false,
    this.isRequiredParamsComplete = false,
    this.areValuesAndUnitsCoherent = false,
    this.isRefRangeAccurate = false,
    this.isAttachedDocMatched = false,
    this.isFormatValid = false,
    this.areTechnicalNotesIncluded = false,
  });

  bool get isAllPassed =>
      isPatientMatchVerified &&
      isRequiredParamsComplete &&
      areValuesAndUnitsCoherent &&
      isRefRangeAccurate &&
      isAttachedDocMatched &&
      isFormatValid &&
      areTechnicalNotesIncluded;

  int get completedCount {
    int c = 0;
    if (isPatientMatchVerified) c++;
    if (isRequiredParamsComplete) c++;
    if (areValuesAndUnitsCoherent) c++;
    if (isRefRangeAccurate) c++;
    if (isAttachedDocMatched) c++;
    if (isFormatValid) c++;
    if (areTechnicalNotesIncluded) c++;
    return c;
  }

  LabValidationChecklist copyWith({
    bool? isPatientMatchVerified,
    bool? isRequiredParamsComplete,
    bool? areValuesAndUnitsCoherent,
    bool? isRefRangeAccurate,
    bool? isAttachedDocMatched,
    bool? isFormatValid,
    bool? areTechnicalNotesIncluded,
  }) {
    return LabValidationChecklist(
      isPatientMatchVerified: isPatientMatchVerified ?? this.isPatientMatchVerified,
      isRequiredParamsComplete: isRequiredParamsComplete ?? this.isRequiredParamsComplete,
      areValuesAndUnitsCoherent: areValuesAndUnitsCoherent ?? this.areValuesAndUnitsCoherent,
      isRefRangeAccurate: isRefRangeAccurate ?? this.isRefRangeAccurate,
      isAttachedDocMatched: isAttachedDocMatched ?? this.isAttachedDocMatched,
      isFormatValid: isFormatValid ?? this.isFormatValid,
      areTechnicalNotesIncluded: areTechnicalNotesIncluded ?? this.areTechnicalNotesIncluded,
    );
  }
}

class LabCorrectionVersion {
  final int versionNumber;
  final DateTime modifiedAt;
  final String modifiedBy;
  final String reason;
  final String changesSummary;

  const LabCorrectionVersion({
    required this.versionNumber,
    required this.modifiedAt,
    required this.modifiedBy,
    required this.reason,
    required this.changesSummary,
  });
}

class LabIncidentItem {
  final String id;
  final String studyCode;
  final String title;
  final String description;
  final DateTime createdAt;
  final String createdBy;
  final String assignedTo;
  final String status; // 'Abierta', 'En revisión', 'Resuelta', 'Cerrada'
  final String? resolutionNotes;
  final DateTime? resolvedAt;

  const LabIncidentItem({
    required this.id,
    required this.studyCode,
    required this.title,
    required this.description,
    required this.createdAt,
    required this.createdBy,
    required this.assignedTo,
    required this.status,
    this.resolutionNotes,
    this.resolvedAt,
  });

  LabIncidentItem copyWith({
    String? id,
    String? studyCode,
    String? title,
    String? description,
    DateTime? createdAt,
    String? createdBy,
    String? assignedTo,
    String? status,
    String? resolutionNotes,
    DateTime? resolvedAt,
  }) {
    return LabIncidentItem(
      id: id ?? this.id,
      studyCode: studyCode ?? this.studyCode,
      title: title ?? this.title,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
      assignedTo: assignedTo ?? this.assignedTo,
      status: status ?? this.status,
      resolutionNotes: resolutionNotes ?? this.resolutionNotes,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }
}

class LabStudyOrder {
  final String id;
  final String requestCode;
  final String patientId;
  final String patientName;
  final String patientClinicalId;
  final String studyName;
  final String testCategory; // Gasometría, Bioquímica, Inmunología, Microbiología
  final String requestingDoctor;
  final String source; // 'MedDetect Interno' o 'Recepción Manual Externa'
  final String? externalLabName;
  final DateTime requestDate;
  final DateTime? sampleDate;
  final DateTime? processedDate;
  final LabRequestPriority priority;
  final LabStudyStatus status;
  final String clinicalIndications;
  final List<LabParameterItem> parameters;
  final List<LabDocumentItem> documents;
  final LabValidationChecklist checklist;
  final String? validatedBy;
  final DateTime? validatedAt;
  final String? registeredBy;
  final bool hasIncident;
  final String? incidentSummary;
  final List<LabCorrectionVersion> versions;
  final List<String> statusTimeline;

  const LabStudyOrder({
    required this.id,
    required this.requestCode,
    required this.patientId,
    required this.patientName,
    required this.patientClinicalId,
    required this.studyName,
    required this.testCategory,
    required this.requestingDoctor,
    required this.source,
    this.externalLabName,
    required this.requestDate,
    this.sampleDate,
    this.processedDate,
    required this.priority,
    required this.status,
    required this.clinicalIndications,
    this.parameters = const [],
    this.documents = const [],
    this.checklist = const LabValidationChecklist(),
    this.validatedBy,
    this.validatedAt,
    this.registeredBy,
    this.hasIncident = false,
    this.incidentSummary,
    this.versions = const [],
    this.statusTimeline = const [],
  });

  LabStudyOrder copyWith({
    String? id,
    String? requestCode,
    String? patientId,
    String? patientName,
    String? patientClinicalId,
    String? studyName,
    String? testCategory,
    String? requestingDoctor,
    String? source,
    String? externalLabName,
    DateTime? requestDate,
    DateTime? sampleDate,
    DateTime? processedDate,
    LabRequestPriority? priority,
    LabStudyStatus? status,
    String? clinicalIndications,
    List<LabParameterItem>? parameters,
    List<LabDocumentItem>? documents,
    LabValidationChecklist? checklist,
    String? validatedBy,
    DateTime? validatedAt,
    String? registeredBy,
    bool? hasIncident,
    String? incidentSummary,
    List<LabCorrectionVersion>? versions,
    List<String>? statusTimeline,
  }) {
    return LabStudyOrder(
      id: id ?? this.id,
      requestCode: requestCode ?? this.requestCode,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      patientClinicalId: patientClinicalId ?? this.patientClinicalId,
      studyName: studyName ?? this.studyName,
      testCategory: testCategory ?? this.testCategory,
      requestingDoctor: requestingDoctor ?? this.requestingDoctor,
      source: source ?? this.source,
      externalLabName: externalLabName ?? this.externalLabName,
      requestDate: requestDate ?? this.requestDate,
      sampleDate: sampleDate ?? this.sampleDate,
      processedDate: processedDate ?? this.processedDate,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      clinicalIndications: clinicalIndications ?? this.clinicalIndications,
      parameters: parameters ?? this.parameters,
      documents: documents ?? this.documents,
      checklist: checklist ?? this.checklist,
      validatedBy: validatedBy ?? this.validatedBy,
      validatedAt: validatedAt ?? this.validatedAt,
      registeredBy: registeredBy ?? this.registeredBy,
      hasIncident: hasIncident ?? this.hasIncident,
      incidentSummary: incidentSummary ?? this.incidentSummary,
      versions: versions ?? this.versions,
      statusTimeline: statusTimeline ?? this.statusTimeline,
    );
  }
}
