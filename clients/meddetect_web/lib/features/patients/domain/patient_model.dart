class PatientModel {
  final String id;
  final String medicalRecordNumber; // Código interno de ficha clínica
  final String nationalId; // RUT / DNI
  final String firstName;
  final String lastName;
  final DateTime birthDate;
  final String gender;
  final String phone;
  final String email;
  final String address;

  // Factores de riesgo respiratorio y antecedentes verificados
  final bool hasSmokingHistory;
  final bool hasAsthma;
  final bool hasCopd;
  final bool hasDiabetes;
  final bool hasHypertension;
  final String? allergyNotes;
  final String? occupationalExposure; // ej. minería, biomasa, asbesto

  final DateTime createdAt;
  final String status; // 'active', 'in_treatment', 'discharged'
  final DateTime? lastConsultationDate;
  final String? lastClinicalActivity;
  final String trackingStatus; // 'En seguimiento activo', 'Estable', 'Alerta respiratoria', 'Alta médica'

  const PatientModel({
    required this.id,
    required this.medicalRecordNumber,
    required this.nationalId,
    required this.firstName,
    required this.lastName,
    required this.birthDate,
    required this.gender,
    required this.phone,
    required this.email,
    required this.address,
    this.hasSmokingHistory = false,
    this.hasAsthma = false,
    this.hasCopd = false,
    this.hasDiabetes = false,
    this.hasHypertension = false,
    this.allergyNotes,
    this.occupationalExposure,
    required this.createdAt,
    this.status = 'active',
    this.lastConsultationDate,
    this.lastClinicalActivity,
    this.trackingStatus = 'En seguimiento activo',
  });

  String get fullName => '$firstName $lastName';

  int get age {
    final now = DateTime.now();
    int a = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      a--;
    }
    return a;
  }

  factory PatientModel.fromJson(Map<String, dynamic> json) {
    return PatientModel(
      id: json['id'] as String,
      medicalRecordNumber: json['medical_record_number'] as String? ?? 'HC-0000',
      nationalId: json['national_id'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      birthDate: json['birth_date'] != null
          ? DateTime.tryParse(json['birth_date'].toString()) ?? DateTime(1980, 1, 1)
          : DateTime(1980, 1, 1),
      gender: json['gender'] as String? ?? 'No especificado',
      phone: json['phone'] as String? ?? '',
      email: json['email'] as String? ?? '',
      address: json['address'] as String? ?? '',
      hasSmokingHistory: json['has_smoking_history'] as bool? ?? false,
      hasAsthma: json['has_asthma'] as bool? ?? false,
      hasCopd: json['has_copd'] as bool? ?? false,
      hasDiabetes: json['has_diabetes'] as bool? ?? false,
      hasHypertension: json['has_hypertension'] as bool? ?? false,
      allergyNotes: json['allergy_notes'] as String?,
      occupationalExposure: json['occupational_exposure'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      status: json['status'] as String? ?? 'active',
      lastConsultationDate: json['last_consultation_date'] != null
          ? DateTime.tryParse(json['last_consultation_date'].toString())
          : null,
      lastClinicalActivity: json['last_clinical_activity'] as String?,
      trackingStatus: json['tracking_status'] as String? ?? 'En seguimiento activo',
    );
  }

  Map<String, dynamic> toJson() {
    final birthDateStr =
        '${birthDate.year.toString().padLeft(4, '0')}-${birthDate.month.toString().padLeft(2, '0')}-${birthDate.day.toString().padLeft(2, '0')}';
    return {
      'id': id,
      'medical_record_number': medicalRecordNumber,
      'national_id': nationalId,
      'first_name': firstName,
      'last_name': lastName,
      'birth_date': birthDateStr,
      'gender': gender,
      'phone': phone,
      'email': email,
      'address': address,
      'has_smoking_history': hasSmokingHistory,
      'has_asthma': hasAsthma,
      'has_copd': hasCopd,
      'has_diabetes': hasDiabetes,
      'has_hypertension': hasHypertension,
      'allergy_notes': allergyNotes,
      'occupational_exposure': occupationalExposure,
      'status': status,
      'last_consultation_date': lastConsultationDate?.toIso8601String(),
      'last_clinical_activity': lastClinicalActivity,
      'tracking_status': trackingStatus,
    };
  }
}
