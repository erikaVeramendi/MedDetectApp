import 'package:flutter/material.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';

class HealthCenterItem {
  final String id;
  final String name;
  final String type;
  final String address;
  final String city;
  final String phone;
  final String emergencyPhone;
  final String hours;
  final bool hasEmergency;
  final bool hasXray;
  final bool hasSpirometry;
  final List<String> specialties;

  const HealthCenterItem({
    required this.id,
    required this.name,
    required this.type,
    required this.address,
    required this.city,
    required this.phone,
    required this.emergencyPhone,
    required this.hours,
    required this.hasEmergency,
    required this.hasXray,
    required this.hasSpirometry,
    required this.specialties,
  });

  factory HealthCenterItem.fromJson(Map<String, dynamic> m) {
    return HealthCenterItem(
      id: m['id']?.toString() ?? 'hc_01',
      name: m['name']?.toString() ?? 'Centro de Salud',
      type: m['type']?.toString() ?? 'Establecimiento Clínico',
      address: m['address']?.toString() ?? '',
      city: m['city']?.toString() ?? '',
      phone: m['phone']?.toString() ?? '',
      emergencyPhone: m['emergency_phone']?.toString() ?? '131',
      hours: m['hours']?.toString() ?? '08:00 - 20:00',
      hasEmergency: m['has_emergency'] as bool? ?? false,
      hasXray: m['has_xray'] as bool? ?? true,
      hasSpirometry: m['has_spirometry'] as bool? ?? false,
      specialties: (m['specialties'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class EducationArticleItem {
  final String id;
  final String topic;
  final String title;
  final String summary;
  final List<String> keyPoints;
  final List<String> warningSigns;

  const EducationArticleItem({
    required this.id,
    required this.topic,
    required this.title,
    required this.summary,
    required this.keyPoints,
    required this.warningSigns,
  });

  factory EducationArticleItem.fromJson(Map<String, dynamic> m) {
    return EducationArticleItem(
      id: m['id']?.toString() ?? 'edu_01',
      topic: m['topic']?.toString() ?? 'respiratorio',
      title: m['title']?.toString() ?? 'Guía Respiratoria',
      summary: m['summary']?.toString() ?? '',
      keyPoints: (m['key_points'] as List? ?? []).map((e) => e.toString()).toList(),
      warningSigns: (m['warning_signs'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class CatalogRepository extends ChangeNotifier {
  final ApiClient _api = ApiClient.instance;

  List<HealthCenterItem> _centers = const [
    HealthCenterItem(
      id: 'hc_001',
      name: 'Hospital Clínico Central — Policlínico de Neumología y Tórax',
      type: 'Hospital de Alta Complejidad',
      address: 'Av. Libertador 1420, Pabellón B, Piso 3',
      city: 'Centro',
      phone: '+56 2 2480 9100',
      emergencyPhone: '131',
      hours: 'Urgencias Respiratorias 24/7 • Consultas 08:00 - 19:00',
      hasEmergency: true,
      hasXray: true,
      hasSpirometry: true,
      specialties: ['Neumología', 'Urgencia Respiratoria', 'Radiología Torácica', 'Gases Arteriales'],
    ),
    HealthCenterItem(
      id: 'hc_002',
      name: 'Centro Respiratorio Integral Norte (Sala ERA / IRA)',
      type: 'Atención Primaria Respiratoria',
      address: 'Av. Los Pinos 745, Sector Norte',
      city: 'Zona Norte',
      phone: '+56 2 2511 3300',
      emergencyPhone: '131',
      hours: 'Lunes a Sábado 08:00 - 20:00',
      hasEmergency: false,
      hasXray: true,
      hasSpirometry: true,
      specialties: ['Control de Asma y EPOC', 'Kinesioterapia Respiratoria', 'Vacunatorio'],
    ),
    HealthCenterItem(
      id: 'hc_003',
      name: 'Instituto Nacional del Tórax y Rehabilitación Pulmonar',
      type: 'Instituto Especializado',
      address: 'Calle José Manuel Infante 717',
      city: 'Zona Oriente',
      phone: '+56 2 2575 4000',
      emergencyPhone: '131',
      hours: 'Urgencias 24/7 • Policlínico 08:00 - 17:30',
      hasEmergency: true,
      hasXray: true,
      hasSpirometry: true,
      specialties: ['Neumología Intervencionista', 'TAC de Tórax', 'Función Pulmonar'],
    ),
  ];

  List<EducationArticleItem> _articles = const [
    EducationArticleItem(
      id: 'edu_asma',
      topic: 'asma',
      title: 'Asma Bronquial: Control Diario y Prevención de Crisis',
      summary: 'El uso constante de tu inhalador controlador mantiene desinflamados tus bronquios y evita crisis nocturnas.',
      keyPoints: [
        'Usa tu inhalador de mantenimiento todos los días en los horarios indicados.',
        'Enjuaga tu boca con agua después de usar corticoides inhalados.',
        'Evita humo de tabaco, polvo concentrado y cambios bruscos de temperatura.',
      ],
      warningSigns: [
        'Falta de aire al hablar o caminar pocos pasos.',
        'Silbidos que no ceden tras el inhalador de rescate.',
      ],
    ),
    EducationArticleItem(
      id: 'edu_epoc',
      topic: 'epoc',
      title: 'EPOC: Cuidados Respiratorios y Rehabilitación Pulmonar',
      summary: 'Suspender el tabaco y el humo de biomasa, mantener tus vacunas al día y practicar respiración con labios fruncidos protege tu función pulmonar.',
      keyPoints: [
        'Evita cualquier exposición a humo de cigarrillo o leña.',
        'Mantén al día vacunas de Influenza y Neumococo.',
        'Informa si aumenta la flema o cambia de color.',
      ],
      warningSigns: [
        'Ahogo en reposo o fiebre mayor a 38 °C.',
      ],
    ),
    EducationArticleItem(
      id: 'edu_inhalador',
      topic: 'inhaladores',
      title: 'Técnica Correcta de Uso del Inhalador y Aerocámara',
      summary: 'Seguir los pasos adecuados asegura que el medicamento llegue directamente a los bronquios.',
      keyPoints: [
        '1. Agita el inhalador 5 segundos y conéctalo a la aerocámara.',
        '2. Exhala todo el aire suavemente antes de presionar.',
        '3. Inhala lento y profundo y mantén el aire 8 a 10 segundos.',
      ],
      warningSigns: [
        'Si usas el inhalador de rescate más de 3 veces por semana, consulta a tu médico.',
      ],
    ),
  ];

  List<HealthCenterItem> get centers => List.unmodifiable(_centers);
  List<EducationArticleItem> get articles => List.unmodifiable(_articles);

  Future<void> syncCatalogs() async {
    try {
      final cRes = await _api.get(ApiEndpoints.healthCenters);
      if (cRes is List && cRes.isNotEmpty) {
        _centers = cRes.whereType<Map<String, dynamic>>().map(HealthCenterItem.fromJson).toList();
      }
      final eRes = await _api.get(ApiEndpoints.respiratoryEducation);
      if (eRes is List && eRes.isNotEmpty) {
        _articles = eRes.whereType<Map<String, dynamic>>().map(EducationArticleItem.fromJson).toList();
      }
      notifyListeners();
    } catch (_) {}
  }
}
