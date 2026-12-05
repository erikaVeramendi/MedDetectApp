class MedicalStudyModel {
  final String id;
  final String internalCode;
  final String patientId;
  final String patientName;
  final String? consultationId;
  final String studyType; // 'RX Tórax PA', 'RX Tórax AP', 'TC Tórax Alta Resolución'
  final DateTime studyDate;
  final String origin; // Procedencia e.g. 'Servicio de Urgencias - Hospital Clínico'
  final String uploadedBy; // Profesional que incorporó el estudio
  final String imageUrl;
  final String? gradCamUrl;
  final String integrityHash; // SHA-256
  final String fileFormat; // 'DICOM (.dcm)', 'PNG 1024x1024'
  final bool isLegible;
  final String processingStatus; // 'Completado (IA)', 'En procesamiento', 'Pendiente de revisión', 'Error de formato'
  final String? aiSummary;
  final String? doctorReviewStatus; // 'Pendiente', 'Convalidado por Médico', 'Discrepancia'

  const MedicalStudyModel({
    required this.id,
    required this.internalCode,
    required this.patientId,
    required this.patientName,
    this.consultationId,
    required this.studyType,
    required this.studyDate,
    required this.origin,
    required this.uploadedBy,
    required this.imageUrl,
    this.gradCamUrl,
    required this.integrityHash,
    required this.fileFormat,
    this.isLegible = true,
    required this.processingStatus,
    this.aiSummary,
    this.doctorReviewStatus = 'Pendiente',
  });

  DateTime get acquiredAt => studyDate;
  String get sha256 => integrityHash;
  String get projection => studyType;
  String? get predictedClass => aiSummary;
  String get qualityStatus => isLegible ? 'Óptima' : 'Observada';
  String get format => fileFormat;
  String get status => processingStatus;
  bool get doctorValidated => doctorReviewStatus == 'Convalidado por Médico';
  double? get confidence => 0.942;
  String? get clinicalReport => aiSummary;
}

typedef MedicalStudyItem = MedicalStudyModel;
