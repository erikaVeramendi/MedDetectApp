import 'package:flutter/material.dart';

class AdminUserItem {
  final String id;
  final String fullName;
  final String email;
  final String role; // 'doctor', 'laboratory', 'admin'
  final String institution;
  final String department;
  final String status; // 'Activo', 'Suspendido', 'Pendiente', 'Deshabilitado'
  final DateTime? lastAccess;
  final DateTime registeredAt;
  final String? suspensionReason;

  const AdminUserItem({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.institution,
    required this.department,
    required this.status,
    this.lastAccess,
    required this.registeredAt,
    this.suspensionReason,
  });

  String get roleDisplayName {
    switch (role) {
      case 'doctor':
        return 'Médico Especialista';
      case 'laboratory':
        return 'Personal de Laboratorio';
      case 'admin':
        return 'Administrador Institucional';
      default:
        return 'Usuario';
    }
  }

  Color get statusColor {
    switch (status) {
      case 'Activo':
        return const Color(0xFF16A34A);
      case 'Pendiente':
        return const Color(0xFFD97706);
      case 'Suspendido':
        return const Color(0xFFDC2626);
      case 'Deshabilitado':
        return const Color(0xFF64748B);
      default:
        return const Color(0xFF475569);
    }
  }

  Color get statusBgColor {
    switch (status) {
      case 'Activo':
        return const Color(0xFFDCFCE7);
      case 'Pendiente':
        return const Color(0xFFFEF3C7);
      case 'Suspendido':
        return const Color(0xFFFEE2E2);
      case 'Deshabilitado':
        return const Color(0xFFF1F5F9);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  AdminUserItem copyWith({
    String? id,
    String? fullName,
    String? email,
    String? role,
    String? institution,
    String? department,
    String? status,
    DateTime? lastAccess,
    DateTime? registeredAt,
    String? suspensionReason,
  }) {
    return AdminUserItem(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      institution: institution ?? this.institution,
      department: department ?? this.department,
      status: status ?? this.status,
      lastAccess: lastAccess ?? this.lastAccess,
      registeredAt: registeredAt ?? this.registeredAt,
      suspensionReason: suspensionReason ?? this.suspensionReason,
    );
  }
}

class InstitutionItem {
  final String id;
  final String name;
  final String code;
  final String address;
  final String phone;
  final String status; // 'Habilitada', 'Deshabilitada'
  final DateTime registeredAt;
  final double storageUsedGb;
  final double storageLimitGb;
  final List<String> departments;
  final int activeUsersCount;

  const InstitutionItem({
    required this.id,
    required this.name,
    required this.code,
    required this.address,
    required this.phone,
    required this.status,
    required this.registeredAt,
    required this.storageUsedGb,
    required this.storageLimitGb,
    required this.departments,
    required this.activeUsersCount,
  });

  InstitutionItem copyWith({
    String? id,
    String? name,
    String? code,
    String? address,
    String? phone,
    String? status,
    DateTime? registeredAt,
    double? storageUsedGb,
    double? storageLimitGb,
    List<String>? departments,
    int? activeUsersCount,
  }) {
    return InstitutionItem(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      status: status ?? this.status,
      registeredAt: registeredAt ?? this.registeredAt,
      storageUsedGb: storageUsedGb ?? this.storageUsedGb,
      storageLimitGb: storageLimitGb ?? this.storageLimitGb,
      departments: departments ?? this.departments,
      activeUsersCount: activeUsersCount ?? this.activeUsersCount,
    );
  }
}

class ServiceHealthItem {
  final String id;
  final String name;
  final String category; // 'API', 'Base de Datos', 'Storage', 'IA', 'Voz', 'Seguridad'
  final String status; // 'Operativo', 'Degradado', 'No disponible', 'Desconocido'
  final int latencyMs;
  final DateTime lastChecked;
  final String details;
  final String? errorCorrelationId;

  const ServiceHealthItem({
    required this.id,
    required this.name,
    required this.category,
    required this.status,
    required this.latencyMs,
    required this.lastChecked,
    required this.details,
    this.errorCorrelationId,
  });

  Color get statusColor {
    switch (status) {
      case 'Operativo':
        return const Color(0xFF16A34A);
      case 'Degradado':
        return const Color(0xFFD97706);
      case 'No disponible':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF64748B);
    }
  }

  Color get statusBgColor {
    switch (status) {
      case 'Operativo':
        return const Color(0xFFDCFCE7);
      case 'Degradado':
        return const Color(0xFFFEF3C7);
      case 'No disponible':
        return const Color(0xFFFEE2E2);
      default:
        return const Color(0xFFF1F5F9);
    }
  }
}

class AiModelItem {
  final String id;
  final String name;
  final String task;
  final String version;
  final String status; // 'Activo', 'En mantenimiento', 'Degradado'
  final DateTime deployedAt;
  final double accuracyRate;
  final int averageLatencyMs;
  final int totalInferences;
  final int failedTasks;
  final String supportedInputs;

  const AiModelItem({
    required this.id,
    required this.name,
    required this.task,
    required this.version,
    required this.status,
    required this.deployedAt,
    required this.accuracyRate,
    required this.averageLatencyMs,
    required this.totalInferences,
    required this.failedTasks,
    required this.supportedInputs,
  });

  AiModelItem copyWith({
    String? id,
    String? name,
    String? task,
    String? version,
    String? status,
    DateTime? deployedAt,
    double? accuracyRate,
    int? averageLatencyMs,
    int? totalInferences,
    int? failedTasks,
    String? supportedInputs,
  }) {
    return AiModelItem(
      id: id ?? this.id,
      name: name ?? this.name,
      task: task ?? this.task,
      version: version ?? this.version,
      status: status ?? this.status,
      deployedAt: deployedAt ?? this.deployedAt,
      accuracyRate: accuracyRate ?? this.accuracyRate,
      averageLatencyMs: averageLatencyMs ?? this.averageLatencyMs,
      totalInferences: totalInferences ?? this.totalInferences,
      failedTasks: failedTasks ?? this.failedTasks,
      supportedInputs: supportedInputs ?? this.supportedInputs,
    );
  }
}

class TechnicalIncidentItem {
  final String id;
  final String title;
  final String description;
  final String component;
  final String severity; // 'Crítica', 'Alta', 'Media', 'Baja'
  final String status; // 'Abierta', 'En investigación', 'En resolución', 'Resuelta', 'Cerrada'
  final DateTime createdAt;
  final String assignedTo;
  final String? resolutionNotes;
  final DateTime? resolvedAt;

  const TechnicalIncidentItem({
    required this.id,
    required this.title,
    required this.description,
    required this.component,
    required this.severity,
    required this.status,
    required this.createdAt,
    required this.assignedTo,
    this.resolutionNotes,
    this.resolvedAt,
  });

  Color get severityColor {
    switch (severity) {
      case 'Crítica':
        return const Color(0xFFDC2626);
      case 'Alta':
        return const Color(0xFFEA580C);
      case 'Media':
        return const Color(0xFFD97706);
      case 'Baja':
        return const Color(0xFF2563EB);
      default:
        return const Color(0xFF64748B);
    }
  }

  Color get statusColor {
    switch (status) {
      case 'Abierta':
        return const Color(0xFFDC2626);
      case 'En investigación':
      case 'En resolución':
        return const Color(0xFFD97706);
      case 'Resuelta':
      case 'Cerrada':
        return const Color(0xFF16A34A);
      default:
        return const Color(0xFF64748B);
    }
  }

  TechnicalIncidentItem copyWith({
    String? id,
    String? title,
    String? description,
    String? component,
    String? severity,
    String? status,
    DateTime? createdAt,
    String? assignedTo,
    String? resolutionNotes,
    DateTime? resolvedAt,
  }) {
    return TechnicalIncidentItem(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      component: component ?? this.component,
      severity: severity ?? this.severity,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      assignedTo: assignedTo ?? this.assignedTo,
      resolutionNotes: resolutionNotes ?? this.resolutionNotes,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }
}

class BackupJobItem {
  final String id;
  final String type; // 'Completo', 'Incremental'
  final DateTime executedAt;
  final double sizeMb;
  final String status; // 'Completado', 'Fallido'
  final bool verifiedRecoverable;
  final String storageLocation;

  const BackupJobItem({
    required this.id,
    required this.type,
    required this.executedAt,
    required this.sizeMb,
    required this.status,
    required this.verifiedRecoverable,
    required this.storageLocation,
  });
}

class SystemSettingItem {
  final String key;
  final String label;
  final String value;
  final String category;
  final bool isSensitive;
  final String description;

  const SystemSettingItem({
    required this.key,
    required this.label,
    required this.value,
    required this.category,
    this.isSensitive = false,
    required this.description,
  });

  SystemSettingItem copyWith({
    String? key,
    String? label,
    String? value,
    String? category,
    bool? isSensitive,
    String? description,
  }) {
    return SystemSettingItem(
      key: key ?? this.key,
      label: label ?? this.label,
      value: value ?? this.value,
      category: category ?? this.category,
      isSensitive: isSensitive ?? this.isSensitive,
      description: description ?? this.description,
    );
  }
}

class RolePermissionItem {
  final String area;
  final String functionality;
  final bool adminAllowed;
  final bool doctorAllowed;
  final bool labAllowed;
  final String note;

  const RolePermissionItem({
    required this.area,
    required this.functionality,
    required this.adminAllowed,
    required this.doctorAllowed,
    required this.labAllowed,
    required this.note,
  });
}

class AuditLogEntry {
  final String id;
  final String userEmail;
  final String userRole;
  final String action;
  final String resource;
  final String ipAddress;
  final DateTime timestamp;
  final String status; // 'SUCCESS', 'DENIED', 'WARNING', 'SECURITY_ALERT'
  final String? correlationId;

  const AuditLogEntry({
    required this.id,
    required this.userEmail,
    required this.userRole,
    required this.action,
    required this.resource,
    required this.ipAddress,
    required this.timestamp,
    required this.status,
    this.correlationId,
  });
}

class InstitutionalMetricsModel {
  final int totalConsultationsMonth;
  final int totalAiInferences;
  final double aiMedicalAgreementRate;
  final int activeClinicians;
  final int totalFollowUpsCompleted;

  const InstitutionalMetricsModel({
    required this.totalConsultationsMonth,
    required this.totalAiInferences,
    required this.aiMedicalAgreementRate,
    required this.activeClinicians,
    required this.totalFollowUpsCompleted,
  });
}
