/// Constantes del sistema MedDetect
class AppConstants {
  AppConstants._();

  static const String appName = 'MedDetect';
  static const String appVersion = '1.0.0 (Research Prototype)';
  static const String appSubtitle = 'Sistema de Apoyo Clínico en Patologías Respiratorias con IA Explicable';

  // Descargo de responsabilidad ético y legal obligatorio
  static const String clinicalDisclaimer = 
      'Aviso Ético / Legal: MedDetect es un prototipo experimental para investigación y soporte de decisiones clínicas. '
      'Los análisis de IA no constituyen un diagnóstico médico definitivo y requieren convalidación por un profesional facultativo.';

  // Roles permitidos (RBAC)
  static const String roleDoctor = 'doctor';
  static const String roleAdmin = 'admin';
  static const String rolePatient = 'patient';

  // Patologías evaluadas por el módulo de visión
  static const List<String> respiratoryConditions = [
    'Normal (Sin hallazgos patológicos)',
    'Neumonía Bacteriana',
    'Neumonía Viral',
    'COVID-19',
    'Infiltrado / Opacidad Focal',
  ];

  // Tipos de proyección de RX Torácica
  static const List<String> xRayProjections = [
    'Anteroposterior (AP)',
    'Posteroanterior (PA)',
    'Lateral Izquierda',
  ];
}
