class PathologyProbability {
  final String pathologyName;
  final double probability; // 0.0 to 1.0
  final bool isPrimary;

  const PathologyProbability({
    required this.pathologyName,
    required this.probability,
    this.isPrimary = false,
  });
}

class AiAnalysisModel {
  final String id;
  final String studyId;
  final String patientId;
  final String patientName;
  final String modelName; // 'MedDetect-RespNet-v2 (EfficientNet-B4 + Grad-CAM)'
  final DateTime? analyzedAt;
  final List<PathologyProbability> probabilities;
  final String regionOfInterestDescription;
  final double sensitivityScore;
  final double specificityScore;
  final double f1Score;

  // Convalidación Médica Facultativa
  final bool isValidatedByDoctor;
  final String? doctorDictamen; // 'agree', 'disagree', 'inconclusive'
  final String? doctorNotes;
  final String? validatedByDoctorName;
  final DateTime? validatedAt;

  const AiAnalysisModel({
    required this.id,
    required this.studyId,
    required this.patientId,
    required this.patientName,
    required this.modelName,
    required this.analyzedAt,
    required this.probabilities,
    required this.regionOfInterestDescription,
    required this.sensitivityScore,
    required this.specificityScore,
    required this.f1Score,
    this.isValidatedByDoctor = false,
    this.doctorDictamen,
    this.doctorNotes,
    this.validatedByDoctorName,
    this.validatedAt,
  });
}
