class UserModel {
  final String id;
  final String email;
  final String fullName;
  final String role; // 'doctor', 'admin', 'patient'
  final String institution;
  final String? medicalLicense;
  final String? avatarUrl;

  const UserModel({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.institution,
    this.medicalLicense,
    this.avatarUrl,
  });

  bool get isDoctor => role == 'doctor';
  bool get isAdmin => role == 'admin';
  bool get isLaboratory => role == 'laboratory';
  bool get isPatient => role == 'patient';

  String get roleDisplayName {
    switch (role) {
      case 'doctor':
        return 'Médico Especialista';
      case 'admin':
        return 'Administrador Institucional';
      case 'laboratory':
        return 'Personal de Laboratorio';
      case 'patient':
        return 'Paciente';
      default:
        return 'Usuario';
    }
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String,
      email: json['email'] as String,
      fullName: json['full_name'] as String,
      role: json['role'] as String,
      institution: json['institution'] as String? ?? 'Hospital Clínico Central',
      medicalLicense: json['medical_license'] as String?,
      avatarUrl: json['avatar_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'full_name': fullName,
    'role': role,
    'institution': institution,
    'medical_license': medicalLicense,
    'avatar_url': avatarUrl,
  };
}
