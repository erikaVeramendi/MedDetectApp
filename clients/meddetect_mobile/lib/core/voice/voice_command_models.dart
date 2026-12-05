import 'package:flutter/material.dart';

enum VoiceControlStatus {
  idle,
  listening,
  processing,
  speaking,
  awaitingConfirmation,
  error;

  String get label {
    switch (this) {
      case VoiceControlStatus.idle:
        return 'Listo para escuchar';
      case VoiceControlStatus.listening:
        return 'Escuchando tu voz...';
      case VoiceControlStatus.processing:
        return 'Interpretando instrucción...';
      case VoiceControlStatus.speaking:
        return 'Respondiendo por voz...';
      case VoiceControlStatus.awaitingConfirmation:
        return 'Confirmación requerida';
      case VoiceControlStatus.error:
        return 'No se pudo completar';
    }
  }

  Color get accentColor {
    switch (this) {
      case VoiceControlStatus.idle:
        return const Color(0xFF0D9488);
      case VoiceControlStatus.listening:
        return const Color(0xFFDC2626);
      case VoiceControlStatus.processing:
        return const Color(0xFF7C3AED);
      case VoiceControlStatus.speaking:
        return const Color(0xFF0284C7);
      case VoiceControlStatus.awaitingConfirmation:
        return const Color(0xFFD97706);
      case VoiceControlStatus.error:
        return const Color(0xFFEF4444);
    }
  }
}

class PendingVoiceConfirmation {
  final String operation;
  final String title;
  final Map<String, String> summaryFields;
  final Map<String, dynamic> payload;
  final String? patientId;
  final String? targetRoute;
  final String editableFieldKey;
  final String initialEditableValue;

  const PendingVoiceConfirmation({
    required this.operation,
    required this.title,
    required this.summaryFields,
    required this.payload,
    this.patientId,
    this.targetRoute,
    this.editableFieldKey = 'notes',
    this.initialEditableValue = '',
  });

  factory PendingVoiceConfirmation.fromDraftJson(
    Map<String, dynamic> m, {
    String? targetRoute,
  }) {
    final rawFields = m['summary_fields'];
    final fields = <String, String>{};
    if (rawFields is Map) {
      rawFields.forEach((k, v) {
        fields[k.toString()] = v?.toString() ?? '';
      });
    }
    final payload = m['payload'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(m['payload'] as Map<String, dynamic>)
        : <String, dynamic>{};

    String editKey = 'notes';
    String editVal = '';
    if (payload.containsKey('clinical_history_notes')) {
      editKey = 'clinical_history_notes';
      editVal = payload['clinical_history_notes']?.toString() ?? '';
    } else if (payload.containsKey('reason')) {
      editKey = 'reason';
      editVal = payload['reason']?.toString() ?? '';
    } else if (payload.containsKey('notes')) {
      editKey = 'notes';
      editVal = payload['notes']?.toString() ?? '';
    }

    return PendingVoiceConfirmation(
      operation: m['operation']?.toString() ?? 'unknown',
      title: m['title']?.toString() ?? 'Confirmar Operación por Voz',
      summaryFields: fields,
      payload: payload,
      patientId: m['patient_id']?.toString(),
      targetRoute: targetRoute,
      editableFieldKey: editKey,
      initialEditableValue: editVal,
    );
  }
}

class VoiceTurnRecord {
  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final String? targetRoute;
  final bool isEmergency;

  const VoiceTurnRecord({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.targetRoute,
    this.isEmergency = false,
  });
}
