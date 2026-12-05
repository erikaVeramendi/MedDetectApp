/// Validadores para formularios de entrada clínica
class ClinicalValidators {
  ClinicalValidators._();

  static String? requiredField(String? value, [String message = 'Campo obligatorio']) {
    if (value == null || value.trim().isEmpty) {
      return message;
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'El correo electrónico es requerido';
    }
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Formato de correo inválido';
    }
    return null;
  }

  static String? medicalRecordId(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'El N° de Historia / Documento es obligatorio';
    }
    if (value.trim().length < 3) {
      return 'Debe tener al menos 3 caracteres';
    }
    return null;
  }
}
