import 'package:flutter/material.dart';

enum StudyStatus {
  solicitado,
  enProceso,
  enRevision,
  informeDisponible,
  observado;

  String get displayName {
    switch (this) {
      case StudyStatus.solicitado:
        return 'Solicitado';
      case StudyStatus.enProceso:
        return 'En procesamiento';
      case StudyStatus.enRevision:
        return 'En revisión médica';
      case StudyStatus.informeDisponible:
        return 'Informe disponible';
      case StudyStatus.observado:
        return 'Con observaciones';
    }
  }

  Color get color {
    switch (this) {
      case StudyStatus.solicitado:
        return const Color(0xFF64748B);
      case StudyStatus.enProceso:
        return const Color(0xFF0284C7);
      case StudyStatus.enRevision:
        return const Color(0xFFD97706);
      case StudyStatus.informeDisponible:
        return const Color(0xFF059669);
      case StudyStatus.observado:
        return const Color(0xFFDC2626);
    }
  }

  IconData get icon {
    switch (this) {
      case StudyStatus.solicitado:
        return Icons.assignment_outlined;
      case StudyStatus.enProceso:
        return Icons.hourglass_top_rounded;
      case StudyStatus.enRevision:
        return Icons.rate_review_outlined;
      case StudyStatus.informeDisponible:
        return Icons.check_circle_outline_rounded;
      case StudyStatus.observado:
        return Icons.warning_amber_rounded;
    }
  }
}

enum DataProvenance {
  declaredByPatient,
  registeredByDoctor,
  validatedByLab,
  aiGenerated;

  String get label {
    switch (this) {
      case DataProvenance.declaredByPatient:
        return 'Declarado por el paciente';
      case DataProvenance.registeredByDoctor:
        return 'Registrado por médico';
      case DataProvenance.validatedByLab:
        return 'Validado por laboratorio';
      case DataProvenance.aiGenerated:
        return 'Proceso IA (Autorizado)';
    }
  }

  Color get badgeColor {
    switch (this) {
      case DataProvenance.declaredByPatient:
        return const Color(0xFF0284C7);
      case DataProvenance.registeredByDoctor:
        return const Color(0xFF0D9488);
      case DataProvenance.validatedByLab:
        return const Color(0xFF7C3AED);
      case DataProvenance.aiGenerated:
        return const Color(0xFFEA580C);
    }
  }
}

class PatientProfileData {
  final String id;
  final String fullName;
  final String nationalId;
  final String medicalRecordNumber;
  final DateTime birthDate;
  final String gender;
  final String phone;
  final String email;
  final String address;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final String bloodType;
  final double fontSizeScale;
  final bool highContrast;
  final bool reducedMotion;
  final double voiceSpeed;
  final bool notifyByEmail;
  final bool notifyByPush;
  final bool notifyBySms;

  const PatientProfileData({
    required this.id,
    required this.fullName,
    required this.nationalId,
    required this.medicalRecordNumber,
    required this.birthDate,
    required this.gender,
    required this.phone,
    required this.email,
    required this.address,
    required this.emergencyContactName,
    required this.emergencyContactPhone,
    this.bloodType = 'O Rh (+)',
    this.fontSizeScale = 1.0,
    this.highContrast = false,
    this.reducedMotion = false,
    this.voiceSpeed = 1.0,
    this.notifyByEmail = true,
    this.notifyByPush = true,
    this.notifyBySms = false,
  });

  int get age {
    final now = DateTime.now();
    int a = now.year - birthDate.year;
    if (now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day)) {
      a--;
    }
    return a;
  }

  PatientProfileData copyWith({
    String? fullName,
    String? nationalId,
    String? medicalRecordNumber,
    String? gender,
    String? phone,
    String? email,
    String? address,
    String? emergencyContactName,
    String? emergencyContactPhone,
    double? fontSizeScale,
    bool? highContrast,
    bool? reducedMotion,
    double? voiceSpeed,
    bool? notifyByEmail,
    bool? notifyByPush,
    bool? notifyBySms,
  }) {
    return PatientProfileData(
      id: id,
      fullName: fullName ?? this.fullName,
      nationalId: nationalId ?? this.nationalId,
      medicalRecordNumber: medicalRecordNumber ?? this.medicalRecordNumber,
      birthDate: birthDate,
      gender: gender ?? this.gender,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      emergencyContactName: emergencyContactName ?? this.emergencyContactName,
      emergencyContactPhone: emergencyContactPhone ?? this.emergencyContactPhone,
      bloodType: bloodType,
      fontSizeScale: fontSizeScale ?? this.fontSizeScale,
      highContrast: highContrast ?? this.highContrast,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      voiceSpeed: voiceSpeed ?? this.voiceSpeed,
      notifyByEmail: notifyByEmail ?? this.notifyByEmail,
      notifyByPush: notifyByPush ?? this.notifyByPush,
      notifyBySms: notifyBySms ?? this.notifyBySms,
    );
  }
}

class PatientHealthItem {
  final String id;
  final String category; // 'Alergias', 'Condición Respiratoria', 'Signos y Capacidad', 'Fármaco Activo'
  final String title;
  final String value;
  final String details;
  final DataProvenance provenance;
  final DateTime date;
  final String authorName;

  const PatientHealthItem({
    required this.id,
    required this.category,
    required this.title,
    required this.value,
    required this.details,
    required this.provenance,
    required this.date,
    required this.authorName,
  });
}

class PatientConsultationItem {
  final String id;
  final DateTime date;
  final String doctorName;
  final String specialty;
  final String institution;
  final String summary;
  final List<String> sharedSymptoms;
  final List<String> indications;
  final List<String> linkedStudies;
  final String nextSteps;
  final bool isPublished;
  final DateTime publishedDate;

  const PatientConsultationItem({
    required this.id,
    required this.date,
    required this.doctorName,
    required this.specialty,
    required this.institution,
    required this.summary,
    required this.sharedSymptoms,
    required this.indications,
    required this.linkedStudies,
    required this.nextSteps,
    required this.isPublished,
    required this.publishedDate,
  });
}

class LabFindingItem {
  final String testName;
  final String result;
  final String referenceRange;
  final String unit;
  final bool isAbnormal;

  const LabFindingItem({
    required this.testName,
    required this.result,
    required this.referenceRange,
    required this.unit,
    this.isAbnormal = false,
  });
}

class PatientStudyItem {
  final String id;
  final String code;
  final String title;
  final DateTime requestedDate;
  final DateTime? performedDate;
  final String modality;
  final String department;
  final StudyStatus status;
  final bool isImageAuthorized;
  final String? imageUrl;
  final String? gradCamUrl;
  final bool hasGradCam;
  final String? medicalReport;
  final List<LabFindingItem> labFindings;
  final bool aiAnalysisAuthorized;
  final String? aiFindings;
  final String? aiSimpleLanguageExplanation;
  final DateTime? publishedDate;
  final String? publishedBy;
  final bool canDownloadPdf;

  const PatientStudyItem({
    required this.id,
    required this.code,
    required this.title,
    required this.requestedDate,
    this.performedDate,
    required this.modality,
    required this.department,
    required this.status,
    this.isImageAuthorized = false,
    this.imageUrl,
    this.gradCamUrl,
    this.hasGradCam = false,
    this.medicalReport,
    this.labFindings = const [],
    this.aiAnalysisAuthorized = false,
    this.aiFindings,
    this.aiSimpleLanguageExplanation,
    this.publishedDate,
    this.publishedBy,
    this.canDownloadPdf = true,
  });
}

class PatientSymptomLogItem {
  final String id;
  final DateTime timestamp;
  final List<String> symptoms;
  final int mmrcGrade; // 0 a 4
  final int intensityScore; // 1 a 10
  final String perceivedEvolution; // 'Mejor', 'Igual', 'Peor'
  final String observations;
  final bool isDraft;
  final bool reviewedByDoctor;
  final String? doctorFeedback;

  const PatientSymptomLogItem({
    required this.id,
    required this.timestamp,
    required this.symptoms,
    required this.mmrcGrade,
    required this.intensityScore,
    required this.perceivedEvolution,
    required this.observations,
    this.isDraft = false,
    this.reviewedByDoctor = false,
    this.doctorFeedback,
  });

  String get mmrcDescription {
    switch (mmrcGrade) {
      case 0:
        return 'Grado 0: Solo falta de aire ante ejercicio muy intenso';
      case 1:
        return 'Grado 1: Falta de aire al caminar rápido o subir cuesta leve';
      case 2:
        return 'Grado 2: Incapacidad de mantener el paso de personas de mi edad';
      case 3:
        return 'Grado 3: Me detengo a respirar tras caminar 100 metros o unos minutos';
      case 4:
        return 'Grado 4: Falta de aire al vestirme, desvestirme o en reposo';
      default:
        return 'Sin evaluar';
    }
  }

  PatientSymptomLogItem copyWith({
    DateTime? timestamp,
    List<String>? symptoms,
    int? mmrcGrade,
    int? intensityScore,
    String? perceivedEvolution,
    String? observations,
    bool? isDraft,
    bool? reviewedByDoctor,
    String? doctorFeedback,
  }) {
    return PatientSymptomLogItem(
      id: id,
      timestamp: timestamp ?? this.timestamp,
      symptoms: symptoms ?? this.symptoms,
      mmrcGrade: mmrcGrade ?? this.mmrcGrade,
      intensityScore: intensityScore ?? this.intensityScore,
      perceivedEvolution: perceivedEvolution ?? this.perceivedEvolution,
      observations: observations ?? this.observations,
      isDraft: isDraft ?? this.isDraft,
      reviewedByDoctor: reviewedByDoctor ?? this.reviewedByDoctor,
      doctorFeedback: doctorFeedback ?? this.doctorFeedback,
    );
  }
}

class PatientDocumentItem {
  final String id;
  final String title;
  final String category; // 'published', 'uploaded', 'in_review'
  final String fileType; // 'PDF', 'DICOM', 'JPEG', 'TXT'
  final DateTime date;
  final int sizeBytes;
  final String statusDescription;
  final String provenance;
  final bool downloadAllowed;
  final String previewExcerpt;

  const PatientDocumentItem({
    required this.id,
    required this.title,
    required this.category,
    required this.fileType,
    required this.date,
    required this.sizeBytes,
    required this.statusDescription,
    required this.provenance,
    this.downloadAllowed = true,
    required this.previewExcerpt,
  });

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class PatientNotificationItem {
  final String id;
  final String title;
  final String message;
  final String category; // 'report', 'correction', 'indication', 'tracking', 'security'
  final DateTime timestamp;
  final bool isRead;
  final String targetRoute;

  const PatientNotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.timestamp,
    this.isRead = false,
    required this.targetRoute,
  });

  Color get categoryColor {
    switch (category) {
      case 'report':
        return const Color(0xFF0D9488);
      case 'correction':
        return const Color(0xFF2563EB);
      case 'indication':
        return const Color(0xFF7C3AED);
      case 'tracking':
        return const Color(0xFFD97706);
      case 'security':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF64748B);
    }
  }

  IconData get icon {
    switch (category) {
      case 'report':
        return Icons.biotech_rounded;
      case 'correction':
        return Icons.edit_note_rounded;
      case 'indication':
        return Icons.medical_services_rounded;
      case 'tracking':
        return Icons.trending_up_rounded;
      case 'security':
        return Icons.security_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  PatientNotificationItem copyWith({bool? isRead}) {
    return PatientNotificationItem(
      id: id,
      title: title,
      message: message,
      category: category,
      timestamp: timestamp,
      isRead: isRead ?? this.isRead,
      targetRoute: targetRoute,
    );
  }
}

class PatientConsentItem {
  final String id;
  final String title;
  final String description;
  final String version;
  final DateTime acceptedDate;
  final bool isActive;

  const PatientConsentItem({
    required this.id,
    required this.title,
    required this.description,
    required this.version,
    required this.acceptedDate,
    this.isActive = true,
  });

  PatientConsentItem copyWith({bool? isActive}) {
    return PatientConsentItem(
      id: id,
      title: title,
      description: description,
      version: version,
      acceptedDate: acceptedDate,
      isActive: isActive ?? this.isActive,
    );
  }
}

class PatientSessionItem {
  final String id;
  final String device;
  final String browser;
  final String ipAddress;
  final DateTime lastActive;
  final bool isCurrent;

  const PatientSessionItem({
    required this.id,
    required this.device,
    required this.browser,
    required this.ipAddress,
    required this.lastActive,
    this.isCurrent = false,
  });
}
