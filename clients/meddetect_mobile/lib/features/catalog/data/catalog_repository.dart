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

  List<HealthCenterItem> _centers = const [];
  List<EducationArticleItem> _articles = const [];

  List<HealthCenterItem> get centers => List.unmodifiable(_centers);
  List<EducationArticleItem> get articles => List.unmodifiable(_articles);

  Future<void> syncCatalogs() async {
    try {
      final cRes = await _api.get(ApiEndpoints.healthCenters);
      if (cRes is List) {
        _centers = cRes.whereType<Map<String, dynamic>>().map(HealthCenterItem.fromJson).toList();
      }
      final eRes = await _api.get(ApiEndpoints.respiratoryEducation);
      if (eRes is List) {
        _articles = eRes.whereType<Map<String, dynamic>>().map(EducationArticleItem.fromJson).toList();
      }
      notifyListeners();
    } catch (_) {
      // Sin fallback local: si el backend está offline, los catálogos permanecen vacíos
    }
  }
}
