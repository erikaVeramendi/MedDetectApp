import 'package:flutter/material.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';

class AppointmentItem {
  final String id;
  final String patientId;
  final String patientName;
  final String doctorName;
  final String specialty;
  final String institution;
  final DateTime scheduledAt;
  final String reason;
  final String modality;
  final String status; // requested | confirmed | scheduled | rescheduled | cancelled | completed
  final String? notes;

  const AppointmentItem({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.doctorName,
    required this.specialty,
    required this.institution,
    required this.scheduledAt,
    required this.reason,
    required this.modality,
    required this.status,
    this.notes,
  });

  bool get isCancelled => status == 'cancelled';
  bool get isUpcoming => !isCancelled && scheduledAt.isAfter(DateTime.now().subtract(const Duration(hours: 2)));

  String get statusLabel {
    switch (status) {
      case 'confirmed':
        return 'Confirmada';
      case 'requested':
        return 'Solicitada (en revisión)';
      case 'rescheduled':
        return 'Reprogramada';
      case 'cancelled':
        return 'Cancelada';
      case 'completed':
        return 'Realizada';
      default:
        return 'Programada';
    }
  }

  factory AppointmentItem.fromJson(Map<String, dynamic> m) {
    return AppointmentItem(
      id: m['id']?.toString() ?? 'apt_${DateTime.now().millisecondsSinceEpoch}',
      patientId: m['patient_id']?.toString() ?? 'pat_004',
      patientName: m['patient_name']?.toString() ?? 'Paciente MedDetect',
      doctorName: m['doctor_name']?.toString() ?? 'Dra. Camila Valenzuela',
      specialty: m['specialty']?.toString() ?? 'Neumología y Patologías Respiratorias',
      institution: m['institution']?.toString() ?? 'Hospital Clínico Central • Policlínico de Tórax',
      scheduledAt: DateTime.tryParse(m['scheduled_at']?.toString() ?? '') ??
          DateTime.now().add(const Duration(days: 3)),
      reason: m['reason']?.toString() ?? 'Control clínico respiratorio',
      modality: m['modality']?.toString() ?? 'Presencial',
      status: m['status']?.toString() ?? 'confirmed',
      notes: m['notes']?.toString(),
    );
  }
}

class AppointmentsRepository extends ChangeNotifier {
  final ApiClient _api = ApiClient.instance;

  final List<AppointmentItem> _appointments = [
    AppointmentItem(
      id: 'apt_seed_001',
      patientId: 'pat_004',
      patientName: 'Carlos Morales Vega',
      doctorName: 'Dra. Camila Valenzuela',
      specialty: 'Neumología y Control de Asma',
      institution: 'Hospital Clínico Central • Policlínico de Tórax',
      scheduledAt: DateTime.now().add(const Duration(days: 3, hours: 2)),
      reason: 'Control evolutivo de asma bronquial y revisión de espirometría',
      modality: 'Presencial',
      status: 'confirmed',
      notes: 'Traer inhalador Budesonida/Formoterol y aerocámara.',
    ),
    AppointmentItem(
      id: 'apt_seed_003',
      patientId: 'pat_001',
      patientName: 'Rosa Elena Fuentes Morales',
      doctorName: 'Dra. Camila Valenzuela',
      specialty: 'Neumología — Control Post-NAC y EPOC',
      institution: 'Hospital Clínico Central • Policlínico de Tórax',
      scheduledAt: DateTime.now().add(const Duration(days: 1, hours: 3)),
      reason: 'Evaluación de radiografía de control Día 14 y ajuste broncodilatador',
      modality: 'Presencial',
      status: 'confirmed',
    ),
    AppointmentItem(
      id: 'apt_seed_004',
      patientId: 'pat_003',
      patientName: 'Mariana Sepúlveda Ríos',
      doctorName: 'Dra. Camila Valenzuela',
      specialty: 'Neumología Crítica / Anticoagulación',
      institution: 'Hospital Clínico Central • Unidad Respiratoria',
      scheduledAt: DateTime.now().add(const Duration(days: 2, hours: 1)),
      reason: 'Control de evolución post-TEP y revisión de Dímero D',
      modality: 'Presencial',
      status: 'confirmed',
    ),
  ];

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  List<AppointmentItem> get appointments => List.unmodifiable(_appointments);

  List<AppointmentItem> forPatient(String patientId) {
    final filtered = _appointments.where((a) => a.patientId == patientId).toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return filtered;
  }

  AppointmentItem? nextAppointmentForPatient(String patientId) {
    final upcoming = forPatient(patientId).where((a) => a.isUpcoming).toList();
    return upcoming.isNotEmpty ? upcoming.first : null;
  }

  List<AppointmentItem> upcomingForDoctor({DateTime? onDate}) {
    final list = _appointments.where((a) {
      if (a.isCancelled) return false;
      if (onDate != null) {
        return a.scheduledAt.year == onDate.year &&
            a.scheduledAt.month == onDate.month &&
            a.scheduledAt.day == onDate.day;
      }
      return true;
    }).toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return list;
  }

  Future<void> syncAppointments({String? patientId}) async {
    _isLoading = true;
    notifyListeners();
    try {
      final res = await _api.get(
        ApiEndpoints.appointments,
        queryParameters: patientId != null ? {'patient_id': patientId} : null,
      );
      if (res is List) {
        final parsed = res.whereType<Map<String, dynamic>>().map(AppointmentItem.fromJson).toList();
        if (parsed.isNotEmpty) {
          if (patientId != null) {
            _appointments.removeWhere((a) => a.patientId == patientId);
            _appointments.addAll(parsed);
          } else {
            _appointments
              ..clear()
              ..addAll(parsed);
          }
        }
      }
    } catch (_) {}
    _isLoading = false;
    notifyListeners();
  }

  Future<AppointmentItem> createAppointment({
    required String patientId,
    String? patientName,
    required DateTime scheduledAt,
    required String reason,
    String modality = 'Presencial',
    String channel = 'mobile',
    String? notes,
  }) async {
    try {
      final res = await _api.post(
        ApiEndpoints.appointments,
        body: {
          'patient_id': patientId,
          if (patientName != null) 'patient_name': patientName,
          'scheduled_at': scheduledAt.toIso8601String(),
          'reason': reason,
          'modality': modality,
          'notes': notes,
          'channel': channel,
        },
      );
      if (res is Map<String, dynamic>) {
        final created = AppointmentItem.fromJson(res);
        _appointments.removeWhere((a) => a.id == created.id);
        _appointments.insert(0, created);
        notifyListeners();
        return created;
      }
    } catch (_) {}

    final fallback = AppointmentItem(
      id: 'apt_${DateTime.now().millisecondsSinceEpoch}',
      patientId: patientId,
      patientName: patientName ?? 'Paciente MedDetect',
      doctorName: 'Dra. Camila Valenzuela',
      specialty: 'Neumología y Patologías Respiratorias',
      institution: 'Hospital Clínico Central • Policlínico de Tórax',
      scheduledAt: scheduledAt,
      reason: reason,
      modality: modality,
      status: 'requested',
      notes: notes,
    );
    _appointments.insert(0, fallback);
    notifyListeners();
    return fallback;
  }

  Future<void> updateAppointmentStatus({
    required String appointmentId,
    required String status,
    DateTime? newScheduledAt,
    String channel = 'mobile',
  }) async {
    final idx = _appointments.indexWhere((a) => a.id == appointmentId);
    if (idx >= 0) {
      final curr = _appointments[idx];
      _appointments[idx] = AppointmentItem(
        id: curr.id,
        patientId: curr.patientId,
        patientName: curr.patientName,
        doctorName: curr.doctorName,
        specialty: curr.specialty,
        institution: curr.institution,
        scheduledAt: newScheduledAt ?? curr.scheduledAt,
        reason: curr.reason,
        modality: curr.modality,
        status: status,
        notes: curr.notes,
      );
      notifyListeners();
    }

    try {
      await _api.put(
        ApiEndpoints.appointmentDetail(appointmentId),
        body: {
          'status': status,
          if (newScheduledAt != null) 'scheduled_at': newScheduledAt.toIso8601String(),
          'channel': channel,
        },
      );
    } catch (_) {}
  }
}
