import 'package:flutter/foundation.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../domain/institutional_model.dart';

class AdminRepository extends ChangeNotifier {
  static final AdminRepository _instance = AdminRepository._internal();
  factory AdminRepository() => _instance;

  final ApiClient _apiClient = ApiClient.instance;

  AdminRepository._internal() {
    _initializeData();
    syncFromBackend();
  }

  double _dbSizeMb = 12.4;
  double _radiographsSizeMb = 8.2;
  double _documentsSizeMb = 1.6;
  double _totalStorageMb = 22.2;
  int _storageFileCount = 6;

  double get dbSizeMb => _dbSizeMb;
  double get radiographsSizeMb => _radiographsSizeMb;
  double get documentsSizeMb => _documentsSizeMb;
  double get totalStorageMb => _totalStorageMb;
  int get storageFileCount => _storageFileCount;

  int get averageLatencyMs {
    if (_services.isEmpty) return 15;
    final sum = _services.fold<int>(0, (acc, s) => acc + s.latencyMs);
    return (sum / _services.length).round();
  }

  Future<void> syncFromBackend() async {
    try {
      final metricsResp = await _apiClient.get(ApiEndpoints.institutionalMetrics);
      if (metricsResp is Map<String, dynamic>) {
        final probes = metricsResp['service_probes'];
        if (probes is List && probes.isNotEmpty) {
          final realServices = <ServiceHealthItem>[];
          for (var i = 0; i < probes.length; i++) {
            final p = probes[i];
            if (p is Map<String, dynamic>) {
              realServices.add(
                ServiceHealthItem(
                  id: p['id']?.toString() ?? 'srv_$i',
                  name: p['name']?.toString() ?? 'Microservicio',
                  category: p['category']?.toString() ?? 'Infraestructura',
                  status: p['status']?.toString() ?? 'Operativo',
                  latencyMs: (p['latency_ms'] as num?)?.toInt() ?? 10,
                  lastChecked: DateTime.now(),
                  details: p['details']?.toString() ?? 'Sonda HTTP/TCP verificada en vivo.',
                ),
              );
            }
          }
          if (realServices.isNotEmpty) {
            _services
              ..clear()
              ..addAll(realServices);
          }
        }

        final storage = metricsResp['storage_telemetry'];
        if (storage is Map<String, dynamic>) {
          _dbSizeMb = (storage['db_size_mb'] as num?)?.toDouble() ?? _dbSizeMb;
          _radiographsSizeMb = (storage['radiographs_size_mb'] as num?)?.toDouble() ?? _radiographsSizeMb;
          _documentsSizeMb = (storage['documents_size_mb'] as num?)?.toDouble() ?? _documentsSizeMb;
          _totalStorageMb = (storage['total_size_mb'] as num?)?.toDouble() ??
              (_dbSizeMb + _radiographsSizeMb + _documentsSizeMb);
          _storageFileCount = (storage['file_count'] as num?)?.toInt() ?? _storageFileCount;
        }
      }
    } catch (_) {}

    try {
      final usersResp = await _apiClient.get(ApiEndpoints.usersManagement);
      if (usersResp is List && usersResp.isNotEmpty) {
        final backendUsers = <AdminUserItem>[];
        for (final item in usersResp) {
          if (item is Map<String, dynamic>) {
            final email = (item['email'] as String?) ?? '';
            final id = (item['id'] as String?) ?? 'usr_db';
            final fullName = (item['full_name'] as String?) ?? 'Usuario';
            final role = (item['role'] as String?) ?? 'doctor';
            final specialty = (item['specialty'] as String?) ?? 'Departamento Clínico';
            final isActive = (item['is_active'] as bool?) ?? true;
            backendUsers.add(
              AdminUserItem(
                id: id,
                fullName: fullName,
                email: email,
                role: role,
                institution: 'Hospital Clínico Central',
                department: specialty,
                status: isActive ? 'Activo' : 'Suspendido',
                lastAccess: DateTime.now(),
                registeredAt: item['created_at'] != null
                    ? (DateTime.tryParse(item['created_at'].toString()) ?? DateTime.now())
                    : DateTime.now(),
              ),
            );
          }
        }
        if (backendUsers.isNotEmpty) {
          _users
            ..clear()
            ..addAll(backendUsers);
        }
      }

      final logsResp = await _apiClient.get(ApiEndpoints.auditLogs);
      if (logsResp is List && logsResp.isNotEmpty) {
        final backendLogs = <AuditLogEntry>[];
        for (final raw in logsResp) {
          if (raw is Map<String, dynamic>) {
            final id = raw['id']?.toString() ?? 'log_db';
            backendLogs.add(
              AuditLogEntry(
                id: id,
                userEmail: raw['user_email']?.toString() ?? 'sistema@meddetect.cl',
                userRole: raw['user_role']?.toString() ?? 'admin',
                action: raw['action']?.toString() ?? 'EVENT',
                resource: '${raw['resource'] ?? ''} — ${raw['details'] ?? ''}',
                ipAddress: '127.0.0.1',
                timestamp: raw['timestamp'] != null
                    ? (DateTime.tryParse(raw['timestamp'].toString()) ?? DateTime.now())
                    : DateTime.now(),
                status: 'SUCCESS',
              ),
            );
          }
        }
        if (backendLogs.isNotEmpty) {
          _auditLogs
            ..clear()
            ..addAll(backendLogs);
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  final List<AdminUserItem> _users = [];
  final List<InstitutionItem> _institutions = [];
  final List<ServiceHealthItem> _services = [];
  final List<AiModelItem> _aiModels = [];
  final List<TechnicalIncidentItem> _incidents = [];
  final List<BackupJobItem> _backups = [];
  final List<SystemSettingItem> _settings = [];
  final List<AuditLogEntry> _auditLogs = [];
  final List<RolePermissionItem> _permissions = [];

  List<AdminUserItem> get users => List.unmodifiable(_users);
  List<InstitutionItem> get institutions => List.unmodifiable(_institutions);
  List<ServiceHealthItem> get services => List.unmodifiable(_services);
  List<AiModelItem> get aiModels => List.unmodifiable(_aiModels);
  List<TechnicalIncidentItem> get incidents => List.unmodifiable(_incidents);
  List<BackupJobItem> get backups => List.unmodifiable(_backups);
  List<SystemSettingItem> get settings => List.unmodifiable(_settings);
  List<AuditLogEntry> get auditLogs => List.unmodifiable(_auditLogs);
  List<RolePermissionItem> get permissions => List.unmodifiable(_permissions);

  // Computed metrics
  int get totalActiveUsers => _users.where((u) => u.status == 'Activo').length;
  int get totalSuspendedUsers => _users.where((u) => u.status == 'Suspendido').length;
  int get totalPendingUsers => _users.where((u) => u.status == 'Pendiente').length;
  int get activeIncidentsCount => _incidents.where((i) => i.status == 'Abierta' || i.status == 'En investigación').length;
  int get healthyServicesCount => _services.where((s) => s.status == 'Operativo').length;
  int get totalAiTasksCount => _aiModels.fold<int>(0, (sum, m) => sum + m.totalInferences);
  int get failedAiTasksCount => _aiModels.fold<int>(0, (sum, m) => sum + m.failedTasks);

  void createUser({
    required String fullName,
    required String email,
    required String role,
    required String institution,
    required String department,
  }) {
    final prefix = role == 'doctor' ? 'DOC' : role == 'laboratory' ? 'LAB' : 'ADM';
    final newId = 'usr_${prefix.toLowerCase()}_${(100 + _users.length + 1)}';

    final newUser = AdminUserItem(
      id: newId,
      fullName: fullName,
      email: email,
      role: role,
      institution: institution,
      department: department,
      status: 'Activo',
      registeredAt: DateTime.now(),
    );

    _users.insert(0, newUser);

    _apiClient
        .post(
          ApiEndpoints.usersManagement,
          body: {
            'id': newId,
            'full_name': fullName,
            'email': email,
            'role': role,
            'department': department,
          },
        )
        .catchError((_) => null);

    logAuditEvent(AuditLogEntry(
      id: 'log_${DateTime.now().millisecondsSinceEpoch}',
      userEmail: 'admin.director@meddetect.org',
      userRole: 'admin',
      action: 'CREATE_USER_ACCOUNT',
      resource: '$newId ($fullName - $role)',
      ipAddress: '192.168.10.12',
      timestamp: DateTime.now(),
      status: 'SUCCESS',
      correlationId: 'tx_${newId.hashCode}',
    ));

    notifyListeners();
  }

  void suspendUser(String id, String reason) {
    final idx = _users.indexWhere((u) => u.id == id);
    if (idx != -1) {
      final user = _users[idx];
      _users[idx] = user.copyWith(
        status: 'Suspendido',
        suspensionReason: reason,
      );

      _apiClient
          .put(
            '${ApiEndpoints.usersManagement}/${user.id}/status',
            body: {'is_active': false, 'reason': reason},
          )
          .catchError((_) => null);

      logAuditEvent(AuditLogEntry(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        userEmail: 'admin.director@meddetect.org',
        userRole: 'admin',
        action: 'SUSPEND_USER_ACCOUNT',
        resource: '${user.id} (${user.fullName}) - Motivo: $reason',
        ipAddress: '192.168.10.12',
        timestamp: DateTime.now(),
        status: 'WARNING',
        correlationId: 'tx_${user.id.hashCode}',
      ));

      notifyListeners();
    }
  }

  void reactivateUser(String id) {
    final idx = _users.indexWhere((u) => u.id == id);
    if (idx != -1) {
      final user = _users[idx];
      _users[idx] = user.copyWith(
        status: 'Activo',
        suspensionReason: null,
      );

      _apiClient
          .put(
            '${ApiEndpoints.usersManagement}/${user.id}/status',
            body: {'is_active': true, 'reason': 'Reactivación institucional'},
          )
          .catchError((_) => null);

      logAuditEvent(AuditLogEntry(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        userEmail: 'admin.director@meddetect.org',
        userRole: 'admin',
        action: 'REACTIVATE_USER_ACCOUNT',
        resource: '${user.id} (${user.fullName})',
        ipAddress: '192.168.10.12',
        timestamp: DateTime.now(),
        status: 'SUCCESS',
        correlationId: 'tx_${user.id.hashCode}',
      ));

      notifyListeners();
    }
  }

  void createInstitution({
    required String name,
    required String code,
    required String address,
    required String phone,
    required List<String> departments,
  }) {
    final newInst = InstitutionItem(
      id: 'inst_${(10 + _institutions.length + 1)}',
      name: name,
      code: code,
      address: address,
      phone: phone,
      status: 'Habilitada',
      registeredAt: DateTime.now(),
      storageUsedGb: 2.4,
      storageLimitGb: 250.0,
      departments: departments,
      activeUsersCount: 1,
    );

    _institutions.add(newInst);

    logAuditEvent(AuditLogEntry(
      id: 'log_${DateTime.now().millisecondsSinceEpoch}',
      userEmail: 'admin.director@meddetect.org',
      userRole: 'admin',
      action: 'REGISTER_INSTITUTION',
      resource: '$code - $name',
      ipAddress: '192.168.10.12',
      timestamp: DateTime.now(),
      status: 'SUCCESS',
    ));

    notifyListeners();
  }

  void createIncident(TechnicalIncidentItem incident) {
    _incidents.insert(0, incident);

    logAuditEvent(AuditLogEntry(
      id: 'log_${DateTime.now().millisecondsSinceEpoch}',
      userEmail: 'admin.director@meddetect.org',
      userRole: 'admin',
      action: 'OPEN_TECHNICAL_INCIDENT',
      resource: '${incident.id} (${incident.component})',
      ipAddress: '192.168.10.12',
      timestamp: DateTime.now(),
      status: 'WARNING',
    ));

    notifyListeners();
  }

  void resolveIncident(String id, String notes) {
    final idx = _incidents.indexWhere((i) => i.id == id);
    if (idx != -1) {
      _incidents[idx] = _incidents[idx].copyWith(
        status: 'Resuelta',
        resolutionNotes: notes,
        resolvedAt: DateTime.now(),
      );

      logAuditEvent(AuditLogEntry(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        userEmail: 'admin.director@meddetect.org',
        userRole: 'admin',
        action: 'RESOLVE_TECHNICAL_INCIDENT',
        resource: '$id - Resuelta: $notes',
        ipAddress: '192.168.10.12',
        timestamp: DateTime.now(),
        status: 'SUCCESS',
      ));

      notifyListeners();
    }
  }

  void updateAiModelStatus(String id, String status) {
    final idx = _aiModels.indexWhere((m) => m.id == id);
    if (idx != -1) {
      final model = _aiModels[idx];
      _aiModels[idx] = model.copyWith(status: status);

      logAuditEvent(AuditLogEntry(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        userEmail: 'admin.director@meddetect.org',
        userRole: 'admin',
        action: 'UPDATE_AI_MODEL_STATUS',
        resource: '${model.name} (${model.version}) -> $status',
        ipAddress: '192.168.10.12',
        timestamp: DateTime.now(),
        status: 'SECURITY_ALERT',
      ));

      notifyListeners();
    }
  }

  void updateSystemSetting(String key, String value) {
    final idx = _settings.indexWhere((s) => s.key == key);
    if (idx != -1) {
      final cur = _settings[idx];
      _settings[idx] = cur.copyWith(value: value);

      logAuditEvent(AuditLogEntry(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        userEmail: 'admin.director@meddetect.org',
        userRole: 'admin',
        action: 'UPDATE_SYSTEM_SETTING',
        resource: '$key = $value',
        ipAddress: '192.168.10.12',
        timestamp: DateTime.now(),
        status: 'SUCCESS',
      ));

      notifyListeners();
    }
  }

  void logAuditEvent(AuditLogEntry entry) {
    _auditLogs.insert(0, entry);
    _apiClient
        .post(
          ApiEndpoints.auditLogs,
          body: {
            'user_email': entry.userEmail,
            'user_role': entry.userRole,
            'action': entry.action,
            'resource': entry.resource,
            'details': 'Estado: ${entry.status} | Correlación: ${entry.correlationId ?? 'N/A'}',
          },
        )
        .catchError((_) => null);
  }

  void _initializeData() {
    // 1. Initial Users
    _users.addAll([
      AdminUserItem(
        id: 'usr_doc_001',
        fullName: 'Dra. Camila Valenzuela',
        email: 'dra.valenzuela@meddetect.org',
        role: 'doctor',
        institution: 'Hospital Clínico Central',
        department: 'Servicio de Neumología & UCI Respiratoria',
        status: 'Activo',
        lastAccess: DateTime.now().subtract(const Duration(minutes: 8)),
        registeredAt: DateTime.now().subtract(const Duration(days: 120)),
      ),
      AdminUserItem(
        id: 'usr_adm_002',
        fullName: 'Dr. Roberto Mendoza',
        email: 'admin.director@meddetect.org',
        role: 'admin',
        institution: 'Hospital Clínico Central',
        department: 'Dirección Médica & Informática Clínica',
        status: 'Activo',
        lastAccess: DateTime.now().subtract(const Duration(minutes: 2)),
        registeredAt: DateTime.now().subtract(const Duration(days: 365)),
      ),
      AdminUserItem(
        id: 'usr_lab_003',
        fullName: 'Tec. Manuel González',
        email: 'tm.gonzalez@meddetect.org',
        role: 'laboratory',
        institution: 'Hospital Clínico Central',
        department: 'Laboratorio Clínico & Bioquímica',
        status: 'Activo',
        lastAccess: DateTime.now().subtract(const Duration(minutes: 22)),
        registeredAt: DateTime.now().subtract(const Duration(days: 90)),
      ),
      AdminUserItem(
        id: 'usr_doc_004',
        fullName: 'Dr. Alejandro Soto Pavez',
        email: 'a.soto@meddetect.org',
        role: 'doctor',
        institution: 'Hospital Clínico Central',
        department: 'Urgencia Respiratoria',
        status: 'Activo',
        lastAccess: DateTime.now().subtract(const Duration(hours: 4)),
        registeredAt: DateTime.now().subtract(const Duration(days: 60)),
      ),
      AdminUserItem(
        id: 'usr_lab_005',
        fullName: 'Tec. Marcela Sepúlveda',
        email: 'm.sepulveda@meddetect.org',
        role: 'laboratory',
        institution: 'Clínica Respiratoria Los Andes',
        department: 'Bacteriología y Cultivos',
        status: 'Activo',
        lastAccess: DateTime.now().subtract(const Duration(hours: 6)),
        registeredAt: DateTime.now().subtract(const Duration(days: 45)),
      ),
      AdminUserItem(
        id: 'usr_doc_006',
        fullName: 'Dr. Felipe Cárdenas',
        email: 'f.cardenas@meddetect.org',
        role: 'doctor',
        institution: 'Centro Médico Norte',
        department: 'Medicina Interna',
        status: 'Pendiente',
        registeredAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
      AdminUserItem(
        id: 'usr_doc_007',
        fullName: 'Dra. Beatriz Lara Cruz',
        email: 'b.lara@externo.org',
        role: 'doctor',
        institution: 'Hospital Clínico Central',
        department: 'Broncoscopía Intervencionista',
        status: 'Suspendido',
        lastAccess: DateTime.now().subtract(const Duration(days: 14)),
        registeredAt: DateTime.now().subtract(const Duration(days: 200)),
        suspensionReason: 'Permiso administrativo por perfeccionamiento en el extranjero.',
      ),
    ]);

    // 2. Institutions
    _institutions.addAll([
      InstitutionItem(
        id: 'inst_01',
        name: 'Hospital Clínico Central',
        code: 'HCC-SCL',
        address: 'Av. Santos Dumont 999, Independencia, Santiago',
        phone: '+56 2 2978 8000',
        status: 'Habilitada',
        registeredAt: DateTime(2025, 1, 15),
        storageUsedGb: 54.2,
        storageLimitGb: 250.0,
        departments: const ['Medicina Respiratoria', 'UCI Adulto', 'Laboratorio Clínico', 'Radiodiagnóstico'],
        activeUsersCount: 18,
      ),
      InstitutionItem(
        id: 'inst_02',
        name: 'Clínica Respiratoria Los Andes',
        code: 'ANDES-MED',
        address: 'Av. Las Condes 12438, Las Condes',
        phone: '+56 2 2610 4000',
        status: 'Habilitada',
        registeredAt: DateTime(2025, 6, 1),
        storageUsedGb: 12.8,
        storageLimitGb: 150.0,
        departments: const ['Neumología Pediátrica', 'Laboratorio Función Pulmonar'],
        activeUsersCount: 7,
      ),
      InstitutionItem(
        id: 'inst_03',
        name: 'Centro Médico Norte',
        code: 'CM-NORTE',
        address: 'Av. Recoleta 450, Recoleta',
        phone: '+56 2 2555 1200',
        status: 'Habilitada',
        registeredAt: DateTime(2026, 2, 10),
        storageUsedGb: 1.4,
        storageLimitGb: 100.0,
        departments: const ['Atención Primaria Respiratoria (ERA)'],
        activeUsersCount: 3,
      ),
    ]);

    // 3. Technical Services Health (4 real MedDetect services)
    _services.addAll([
      ServiceHealthItem(
        id: 'srv_db',
        name: 'PostgreSQL 16 (Base de Datos Clínica)',
        category: 'Base de Datos',
        status: 'Operativo',
        latencyMs: 4,
        lastChecked: DateTime.now(),
        details: 'Tablas transaccionales activas en puerto 5432.',
      ),
      ServiceHealthItem(
        id: 'srv_api',
        name: 'Core API :8000 (FastAPI / SQLAlchemy)',
        category: 'API',
        status: 'Operativo',
        latencyMs: 8,
        lastChecked: DateTime.now(),
        details: 'Endpoints clínicos, autenticación JWT y portal respondiendo 200 OK.',
      ),
      ServiceHealthItem(
        id: 'srv_ai_img',
        name: 'Visión IA :8001 (Grad-CAM & Clasificador 12 Patologías)',
        category: 'IA',
        status: 'Operativo',
        latencyMs: 28,
        lastChecked: DateTime.now(),
        details: 'Motor radiológico CLAHE y Grad-CAM operativo en puerto 8001.',
      ),
      ServiceHealthItem(
        id: 'srv_voice',
        name: 'Voz y NLP :8002 (Estructuración Clínica & Pulmi IA)',
        category: 'Voz & IA',
        status: 'Operativo',
        latencyMs: 22,
        lastChecked: DateTime.now(),
        details: 'Asistente Pulmi y estructuración clínica NLP activos en puerto 8002.',
      ),
    ]);

    // 4. AI Models Registry
    _aiModels.addAll([
      AiModelItem(
        id: 'ai_00_thesis',
        name: 'MedDetect-Neumologia-Hybrid-v2.5 (Entrenado Propio)',
        task: 'Clasificación supervisada CIE-10 (180 casos) + TF-IDF N-Gramas + Modelfile Ollama / QLoRA',
        version: 'v2.5.0 (Tesis)',
        status: 'Activo',
        deployedAt: DateTime.now(),
        accuracyRate: 94.4,
        averageLatencyMs: 14,
        totalInferences: 720,
        failedTasks: 0,
        supportedInputs: 'Dictado Clínico Médico y Entrevista de Progreso con Pulmi IA',
      ),
      AiModelItem(
        id: 'ai_01',
        name: 'ResNet-50-Pneumonia-v2.4',
        task: 'Detección y localización de consolidaciones / neumonía',
        version: 'v2.4.1 (Producción)',
        status: 'Activo',
        deployedAt: DateTime(2026, 3, 1),
        accuracyRate: 94.6,
        averageLatencyMs: 420,
        totalInferences: 540,
        failedTasks: 1,
        supportedInputs: 'Radiografía de Tórax PA / AP (DICOM, PNG)',
      ),
      AiModelItem(
        id: 'ai_02',
        name: 'EfficientNet-B4-Resp-v1.8',
        task: 'Clasificación multietiqueta (EPOC, fibrosis, derrame, atelectasia)',
        version: 'v1.8.0 (Producción)',
        status: 'Activo',
        deployedAt: DateTime(2026, 4, 15),
        accuracyRate: 91.8,
        averageLatencyMs: 510,
        totalInferences: 302,
        failedTasks: 0,
        supportedInputs: 'Radiografía de Tórax PA (DICOM, PNG)',
      ),
      AiModelItem(
        id: 'ai_03',
        name: 'Whisper-Medium-Clinical-v3',
        task: 'Reconocimiento de voz médico y dictado sincrónico en tiempo real',
        version: 'v3.0.2 (Local)',
        status: 'Activo',
        deployedAt: DateTime(2026, 5, 20),
        accuracyRate: 96.2,
        averageLatencyMs: 310,
        totalInferences: 680,
        failedTasks: 2,
        supportedInputs: 'Audio PCM WAV / WebM 16kHz',
      ),
      AiModelItem(
        id: 'ai_04',
        name: 'Llama-3-Med-Instruct-8B',
        task: 'Extracción estructurada de anamnesis, motivos de consulta y sugerencias',
        version: 'v1.2.0 (Ollama)',
        status: 'Activo',
        deployedAt: DateTime(2026, 6, 10),
        accuracyRate: 92.5,
        averageLatencyMs: 680,
        totalInferences: 412,
        failedTasks: 0,
        supportedInputs: 'Transcripción de consulta clínica textual',
      ),
    ]);

    // 5. Technical Incidents
    _incidents.addAll([
      TechnicalIncidentItem(
        id: 'INC-ADM-2026-001',
        title: 'Timeout intermitente en descarga de imagen DICOM > 80MB',
        description: 'La boveda S3 reportó latencia elevada al recuperar series de cortes finos de tomografía. Se optimizó el pool de conexiones.',
        component: 'Bóveda de Archivos (MinIO S3)',
        severity: 'Media',
        status: 'Resuelta',
        createdAt: DateTime.now().subtract(const Duration(hours: 18)),
        assignedTo: 'Dr. Roberto Mendoza',
        resolutionNotes: 'Se incrementó el timeout del cliente HTTP de 15s a 45s y se habilitó compresión gzip.',
        resolvedAt: DateTime.now().subtract(const Duration(hours: 15)),
      ),
      TechnicalIncidentItem(
        id: 'INC-ADM-2026-002',
        title: 'Error de token expirado en websocket de notificaciones',
        description: 'Dos terminales de laboratorio reportaron desconexión tras 8 horas de turno sin refresco automático de token.',
        component: 'Broker de Notificaciones',
        severity: 'Baja',
        status: 'Resuelta',
        createdAt: DateTime.now().subtract(const Duration(hours: 8)),
        assignedTo: 'Dr. Roberto Mendoza',
        resolutionNotes: 'Implementado handshake de refresh token silencioso antes de la expiración.',
        resolvedAt: DateTime.now().subtract(const Duration(hours: 6)),
      ),
      TechnicalIncidentItem(
        id: 'INC-ADM-2026-003',
        title: 'Aviso preventivo: Bóveda de almacenamiento al 68% de capacidad',
        description: 'El volumen primario ha alcanzado 68.4 GB. Planificar rotación a almacenamiento secundario frío en 30 días.',
        component: 'Bóveda de Archivos (MinIO S3)',
        severity: 'Media',
        status: 'En investigación',
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
        assignedTo: 'Dr. Roberto Mendoza',
      ),
    ]);

    // 6. Backups
    _backups.addAll([
      BackupJobItem(
        id: 'BKP-2026-1021-0300',
        type: 'Completo',
        executedAt: DateTime.now().subtract(const Duration(hours: 17)),
        sizeMb: 1420.5,
        status: 'Completado',
        verifiedRecoverable: true,
        storageLocation: 's3://meddetect-cold-backups/2026-10-21_full.enc',
      ),
      BackupJobItem(
        id: 'BKP-2026-1020-0300',
        type: 'Completo',
        executedAt: DateTime.now().subtract(const Duration(hours: 41)),
        sizeMb: 1410.2,
        status: 'Completado',
        verifiedRecoverable: true,
        storageLocation: 's3://meddetect-cold-backups/2026-10-20_full.enc',
      ),
    ]);

    // 7. System Settings
    _settings.addAll([
      const SystemSettingItem(
        key: 'platform_name',
        label: 'Nombre Oficial de la Plataforma',
        value: 'MedDetect Respiratorio — Soporte Clínico IA',
        category: 'General',
        description: 'Nombre visible en cabeceras, títulos y reportes oficiales.',
      ),
      const SystemSettingItem(
        key: 'default_institution',
        label: 'Institución Médica Primaria',
        value: 'Hospital Clínico Central / Lab Resp-IA',
        category: 'Institucional',
        description: 'Centro médico por defecto para nuevas derivaciones.',
      ),
      const SystemSettingItem(
        key: 'max_upload_size_mb',
        label: 'Límite Máximo de Subida por Archivo (MB)',
        value: '50',
        category: 'Almacenamiento',
        description: 'Tamaño máximo admitido para estudios DICOM e informes PDF.',
      ),
      const SystemSettingItem(
        key: 'allowed_file_formats',
        label: 'Formatos de Archivo Admitidos',
        value: '.dcm, .pdf, .png, .jpg, .wav, .hl7',
        category: 'Almacenamiento',
        description: 'Extensiones autorizadas y validadas contra MIME types.',
      ),
      const SystemSettingItem(
        key: 'session_timeout_minutes',
        label: 'Inactividad Máxima de Sesión (Minutos)',
        value: '60',
        category: 'Seguridad',
        description: 'Cierre de sesión automático por inactividad según norma de salud.',
      ),
      const SystemSettingItem(
        key: 'voice_audio_retention',
        label: 'Retención de Grabaciones de Voz',
        value: 'Cero persistencia (En memoria hasta transcripción)',
        category: 'Voz & Privacidad',
        description: 'Garantía de privacidad clínica: los audios se descartan post-inferencia.',
      ),
      const SystemSettingItem(
        key: 'urgent_lab_sla_minutes',
        label: 'Plazo Máximo Alerta SLA Lab Urgente (Minutos)',
        value: '45',
        category: 'Operaciones',
        description: 'Dispara alerta de retraso si una gasometría urgente supera este lapso.',
      ),
    ]);

    // 8. Permissions Matrix
    _permissions.addAll([
      const RolePermissionItem(
        area: 'Usuarios y Cuentas',
        functionality: 'Crear, editar y suspender usuarios',
        adminAllowed: true,
        doctorAllowed: false,
        labAllowed: false,
        note: 'Privilegio estrictamente administrativo.',
      ),
      const RolePermissionItem(
        area: 'Configuración del Sistema',
        functionality: 'Modificar parámetros globales e instituciones',
        adminAllowed: true,
        doctorAllowed: false,
        labAllowed: false,
        note: 'Gobernanza institucional.',
      ),
      const RolePermissionItem(
        area: 'Atención Médica',
        functionality: 'Crear consultas, anamnesis y emitir diagnósticos',
        adminAllowed: false,
        doctorAllowed: true,
        labAllowed: false,
        note: 'Privilegio exclusivo del médico facultativo.',
      ),
      const RolePermissionItem(
        area: 'Estudios Diagnósticos',
        functionality: 'Solicitar estudios complementarios al laboratorio',
        adminAllowed: false,
        doctorAllowed: true,
        labAllowed: false,
        note: 'Emisión de órdenes médicas.',
      ),
      const RolePermissionItem(
        area: 'Laboratorio Clínico',
        functionality: 'Registrar parámetros y recepcionar solicitudes',
        adminAllowed: false,
        doctorAllowed: false,
        labAllowed: true,
        note: 'Exclusivo del personal analista de laboratorio.',
      ),
      const RolePermissionItem(
        area: 'Validación de Laboratorio',
        functionality: 'Firmar y publicar resultados validados al expediente',
        adminAllowed: false,
        doctorAllowed: false,
        labAllowed: true,
        note: 'Requiere autorización explícita de validador de calidad.',
      ),
      const RolePermissionItem(
        area: 'Inteligencia Artificial',
        functionality: 'Ejecutar y revisar dictámenes clínicos de IA',
        adminAllowed: false,
        doctorAllowed: true,
        labAllowed: false,
        note: 'El admin solo supervisa modelos, no interpreta clínicamente.',
      ),
      const RolePermissionItem(
        area: 'Auditoría Inmutable',
        functionality: 'Consultar bitácora de eventos y accesos de seguridad',
        adminAllowed: true,
        doctorAllowed: false,
        labAllowed: false,
        note: 'Acceso de solo lectura protegido contra manipulación.',
      ),
      const RolePermissionItem(
        area: 'Incidencias Técnicas',
        functionality: 'Resolver incidencias de infraestructura y servicios',
        adminAllowed: true,
        doctorAllowed: false,
        labAllowed: false,
        note: 'Los médicos y laboratoristas reportan; el admin resuelve.',
      ),
    ]);

    // 9. Initial Audit Logs
    _auditLogs.addAll([
      AuditLogEntry(
        id: 'log_995',
        userEmail: 'admin.director@meddetect.org',
        userRole: 'admin',
        action: 'LOGIN_AUTH_JWT',
        resource: 'Sesión activa en consola institucional',
        ipAddress: '192.168.10.12',
        timestamp: DateTime.now().subtract(const Duration(minutes: 2)),
        status: 'SUCCESS',
        correlationId: 'tx_auth_00995',
      ),
      AuditLogEntry(
        id: 'log_994',
        userEmail: 'tm.gonzalez@meddetect.org',
        userRole: 'laboratory',
        action: 'VALIDATE_STUDY_LAB',
        resource: 'SOL-2026-0791 (Gasometría Arterial Carlos Morales)',
        ipAddress: '192.168.10.33',
        timestamp: DateTime.now().subtract(const Duration(minutes: 15)),
        status: 'SUCCESS',
        correlationId: 'tx_lab_00791',
      ),
      AuditLogEntry(
        id: 'log_993',
        userEmail: 'dra.valenzuela@meddetect.org',
        userRole: 'doctor',
        action: 'AI_INFERENCE_EXEC',
        resource: 'ResNet-50-Pneumonia-v2.4 (std_4401)',
        ipAddress: '192.168.10.45',
        timestamp: DateTime.now().subtract(const Duration(minutes: 32)),
        status: 'SUCCESS',
        correlationId: 'tx_inf_04401',
      ),
      AuditLogEntry(
        id: 'log_992',
        userEmail: 'admin.director@meddetect.org',
        userRole: 'admin',
        action: 'RESOLVE_TECHNICAL_INCIDENT',
        resource: 'INC-ADM-2026-002 (Websocket refresh)',
        ipAddress: '192.168.10.12',
        timestamp: DateTime.now().subtract(const Duration(hours: 6)),
        status: 'SUCCESS',
        correlationId: 'tx_inc_00002',
      ),
      AuditLogEntry(
        id: 'log_991',
        userEmail: 'unknown_external_ip@201.214.88.19',
        userRole: 'unauthenticated',
        action: 'FAILED_LOGIN_ATTEMPT',
        resource: '/api/v1/auth/token (Contraseña errónea 3 veces)',
        ipAddress: '201.214.88.19',
        timestamp: DateTime.now().subtract(const Duration(hours: 9)),
        status: 'SECURITY_ALERT',
        correlationId: 'tx_sec_alert_09',
      ),
    ]);
  }
}
