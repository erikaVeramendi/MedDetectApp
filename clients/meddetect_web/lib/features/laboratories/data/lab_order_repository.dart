import 'package:flutter/foundation.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../domain/lab_order_model.dart';

class LabOrderRepository extends ChangeNotifier {
  static final LabOrderRepository _instance = LabOrderRepository._internal();
  static LabOrderRepository get instance => _instance;
  factory LabOrderRepository() => _instance;

  final ApiClient _apiClient = ApiClient.instance;

  LabOrderRepository._internal() {
    _initializeOrders();
    _initializeIncidents();
    _syncFromBackend();
  }

  final List<LabStudyOrder> _orders = [];
  final List<LabIncidentItem> _incidents = [];

  List<LabStudyOrder> get orders => List.unmodifiable(_orders);
  List<LabIncidentItem> get incidents => List.unmodifiable(_incidents);

  List<LabStudyOrder> getOrdersByPatient(String patientId, {String? patientName}) {
    final normName = (patientName ?? '').trim().toLowerCase();
    return _orders.where((o) {
      if (o.patientId == patientId) return true;
      if (normName.isNotEmpty && o.patientName.toLowerCase().contains(normName)) return true;
      return false;
    }).toList();
  }

  // Exact metrics as requested
  int get pendingRequestsCount => _orders.where((o) => o.status == LabStudyStatus.recibido || o.status == LabStudyStatus.aceptado).length;
  int get inProcessCount => _orders.where((o) => o.status == LabStudyStatus.enProceso).length;
  int get pendingValidationCount => _orders.where((o) => o.status == LabStudyStatus.pendienteValidacion).length;
  int get activeIncidentsCount => _incidents.where((i) => i.status == 'Abierta' || i.status == 'En revisión').length;

  Future<void> syncFromBackend() => _syncFromBackend();

  Future<void> _syncFromBackend() async {
    bool changed = false;
    try {
      final response = await _apiClient.get(ApiEndpoints.labOrders);
      if (response is List && response.isNotEmpty) {
        final backendOrders = <LabStudyOrder>[];
        for (final item in response) {
          if (item is Map<String, dynamic>) {
            backendOrders.add(_orderFromJson(item));
          }
        }
        if (backendOrders.isNotEmpty) {
          _orders
            ..clear()
            ..addAll(backendOrders);
          changed = true;
        }
      }
    } catch (_) {
      // Mantiene datos semilla locales si el backend está offline
    }

    try {
      final incResponse = await _apiClient.get(ApiEndpoints.labIncidents);
      if (incResponse is List) {
        final backendIncidents = <LabIncidentItem>[];
        for (final item in incResponse) {
          if (item is Map<String, dynamic>) {
            backendIncidents.add(
              LabIncidentItem(
                id: item['id']?.toString() ?? 'INC-2026-001',
                studyCode: item['study_code']?.toString() ?? 'SOL-2026-0000',
                title: item['title']?.toString() ?? 'Incidencia analítica',
                description: item['description']?.toString() ?? '',
                createdAt: item['created_at'] != null
                    ? DateTime.tryParse(item['created_at'].toString()) ?? DateTime.now()
                    : DateTime.now(),
                createdBy: item['created_by']?.toString() ?? 'Tec. Manuel González',
                assignedTo: item['assigned_to']?.toString() ?? 'Laboratorio',
                status: item['status']?.toString() ?? 'Abierta',
                resolutionNotes: item['resolution_notes']?.toString(),
                resolvedAt: item['resolved_at'] != null
                    ? DateTime.tryParse(item['resolved_at'].toString())
                    : null,
              ),
            );
          }
        }
        _incidents
          ..clear()
          ..addAll(backendIncidents);
        changed = true;
      }
    } catch (_) {}

    if (changed) {
      notifyListeners();
    }
  }

  Future<LabStudyOrder> createOrder({
    required String patientId,
    required String patientName,
    String patientClinicalId = 'HC-2026',
    required String studyName,
    required String testCategory,
    String requestingDoctor = 'Dra. Camila Valenzuela',
    String clinicalIndications = '',
    LabRequestPriority priority = LabRequestPriority.normal,
    List<LabParameterItem> parameters = const [],
    LabStudyStatus status = LabStudyStatus.recibido,
  }) async {
    final newId = 'lab_${DateTime.now().millisecondsSinceEpoch}';
    final newCode = 'SOL-2026-${(800 + _orders.length + 1).toString().padLeft(4, '0')}';

    final order = LabStudyOrder(
      id: newId,
      requestCode: newCode,
      patientId: patientId,
      patientName: patientName,
      patientClinicalId: patientClinicalId,
      studyName: studyName,
      testCategory: testCategory,
      requestingDoctor: requestingDoctor,
      source: 'MedDetect Interno',
      requestDate: DateTime.now(),
      priority: priority,
      status: status,
      clinicalIndications: clinicalIndications,
      registeredBy: requestingDoctor,
      parameters: parameters,
      statusTimeline: [
        'Orden médica registrada por $requestingDoctor',
      ],
    );

    _orders.insert(0, order);
    _syncOrderCreate(order);
    notifyListeners();
    return order;
  }

  LabStudyOrder _orderFromJson(Map<String, dynamic> json) {
    final paramsRaw = json['parameters'] as List? ?? [];
    final docsRaw = json['documents'] as List? ?? [];
    final checklistRaw = json['checklist'] as Map<String, dynamic>? ?? {};
    final versionsRaw = json['versions'] as List? ?? [];
    final timelineRaw = json['status_timeline'] as List? ?? [];

    return LabStudyOrder(
      id: json['id'] as String,
      requestCode: json['request_code'] as String? ?? 'SOL-2026-0000',
      patientId: json['patient_id'] as String? ?? 'pat_001',
      patientName: json['patient_name'] as String? ?? 'Paciente',
      patientClinicalId: json['patient_clinical_id'] as String? ?? 'HC-2026',
      studyName: json['study_name'] as String? ?? 'Estudio de Laboratorio',
      testCategory: json['test_category'] as String? ?? 'General',
      requestingDoctor: json['requesting_doctor'] as String? ?? 'Dra. Camila Valenzuela',
      source: json['source'] as String? ?? 'MedDetect Interno',
      externalLabName: json['external_lab_name'] as String?,
      requestDate: json['request_date'] != null
          ? DateTime.tryParse(json['request_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      sampleDate: json['sample_date'] != null ? DateTime.tryParse(json['sample_date'].toString()) : null,
      processedDate: json['processed_date'] != null ? DateTime.tryParse(json['processed_date'].toString()) : null,
      priority: (json['priority'] as String?) == 'urgente' ? LabRequestPriority.urgente : LabRequestPriority.normal,
      status: _statusFromString(json['status'] as String? ?? 'recibido'),
      clinicalIndications: json['clinical_indications'] as String? ?? '',
      parameters: paramsRaw.map((p) {
        final m = p as Map<String, dynamic>;
        return LabParameterItem(
          id: m['id'] as String? ?? 'p1',
          name: m['name'] as String? ?? '',
          value: m['value'] as String? ?? '',
          unit: m['unit'] as String? ?? '',
          referenceRange: m['referenceRange'] as String? ?? '',
          isNumeric: m['isNumeric'] as bool? ?? true,
          isOutOfRange: m['isOutOfRange'] as bool? ?? false,
          observation: m['observation'] as String? ?? '',
        );
      }).toList(),
      documents: docsRaw.map((d) {
        final m = d as Map<String, dynamic>;
        return LabDocumentItem(
          id: m['id'] as String? ?? 'doc_1',
          fileName: m['fileName'] as String? ?? 'documento.pdf',
          fileSize: m['fileSize'] as String? ?? '250 KB',
          format: m['format'] as String? ?? 'PDF',
          uploadedAt: m['uploadedAt'] != null
              ? DateTime.tryParse(m['uploadedAt'].toString()) ?? DateTime.now()
              : DateTime.now(),
          uploadedBy: m['uploadedBy'] as String? ?? 'Tec. Manuel González',
          status: m['status'] as String? ?? 'Aceptado',
          rejectionReason: m['rejectionReason'] as String?,
        );
      }).toList(),
      checklist: LabValidationChecklist(
        isPatientMatchVerified: checklistRaw['isPatientMatchVerified'] as bool? ?? false,
        isRequiredParamsComplete: checklistRaw['isRequiredParamsComplete'] as bool? ?? false,
        areValuesAndUnitsCoherent: checklistRaw['areValuesAndUnitsCoherent'] as bool? ?? false,
        isRefRangeAccurate: checklistRaw['isRefRangeAccurate'] as bool? ?? false,
        isAttachedDocMatched: checklistRaw['isAttachedDocMatched'] as bool? ?? false,
        isFormatValid: checklistRaw['isFormatValid'] as bool? ?? false,
        areTechnicalNotesIncluded: checklistRaw['areTechnicalNotesIncluded'] as bool? ?? false,
      ),
      validatedBy: json['validated_by'] as String?,
      validatedAt: json['validated_at'] != null ? DateTime.tryParse(json['validated_at'].toString()) : null,
      registeredBy: json['registered_by'] as String?,
      hasIncident: json['has_incident'] as bool? ?? false,
      incidentSummary: json['incident_summary'] as String?,
      versions: versionsRaw.map((v) {
        final m = v as Map<String, dynamic>;
        return LabCorrectionVersion(
          versionNumber: (m['versionNumber'] as num?)?.toInt() ?? 1,
          modifiedAt: m['modifiedAt'] != null
              ? DateTime.tryParse(m['modifiedAt'].toString()) ?? DateTime.now()
              : DateTime.now(),
          modifiedBy: m['modifiedBy'] as String? ?? 'Tec. Manuel González',
          reason: m['reason'] as String? ?? '',
          changesSummary: m['changesSummary'] as String? ?? '',
        );
      }).toList(),
      statusTimeline: timelineRaw.map((e) => e.toString()).toList(),
    );
  }

  LabStudyStatus _statusFromString(String val) {
    for (final s in LabStudyStatus.values) {
      if (s.name.toLowerCase() == val.toLowerCase()) return s;
    }
    return LabStudyStatus.recibido;
  }

  Map<String, dynamic> _orderToUpdatePayload(LabStudyOrder order) {
    return {
      'status': order.status.name,
      'sample_date': order.sampleDate?.toIso8601String(),
      'processed_date': order.processedDate?.toIso8601String(),
      'parameters': order.parameters
          .map((p) => {
                'id': p.id,
                'name': p.name,
                'value': p.value,
                'unit': p.unit,
                'referenceRange': p.referenceRange,
                'isNumeric': p.isNumeric,
                'isOutOfRange': p.isOutOfRange,
                'observation': p.observation,
              })
          .toList(),
      'documents': order.documents
          .map((d) => {
                'id': d.id,
                'fileName': d.fileName,
                'fileSize': d.fileSize,
                'format': d.format,
                'uploadedAt': d.uploadedAt.toIso8601String(),
                'uploadedBy': d.uploadedBy,
                'status': d.status,
                'rejectionReason': d.rejectionReason,
              })
          .toList(),
      'checklist': {
        'isPatientMatchVerified': order.checklist.isPatientMatchVerified,
        'isRequiredParamsComplete': order.checklist.isRequiredParamsComplete,
        'areValuesAndUnitsCoherent': order.checklist.areValuesAndUnitsCoherent,
        'isRefRangeAccurate': order.checklist.isRefRangeAccurate,
        'isAttachedDocMatched': order.checklist.isAttachedDocMatched,
        'isFormatValid': order.checklist.isFormatValid,
        'areTechnicalNotesIncluded': order.checklist.areTechnicalNotesIncluded,
      },
      'versions': order.versions
          .map((v) => {
                'versionNumber': v.versionNumber,
                'modifiedAt': v.modifiedAt.toIso8601String(),
                'modifiedBy': v.modifiedBy,
                'reason': v.reason,
                'changesSummary': v.changesSummary,
              })
          .toList(),
      'status_timeline': order.statusTimeline,
      'validated_by': order.validatedBy,
      'validated_at': order.validatedAt?.toIso8601String(),
      'registered_by': order.registeredBy,
      'has_incident': order.hasIncident,
      'incident_summary': order.incidentSummary,
    };
  }

  void _syncOrderUpdate(LabStudyOrder order) {
    _apiClient
        .put(
          ApiEndpoints.labOrderDetail(order.id),
          body: _orderToUpdatePayload(order),
        )
        .catchError((_) => null);
  }

  void _syncOrderCreate(LabStudyOrder order) {
    _apiClient
        .post(
          ApiEndpoints.labOrders,
          body: {
            'id': order.id,
            'request_code': order.requestCode,
            'patient_id': order.patientId,
            'patient_name': order.patientName,
            'patient_clinical_id': order.patientClinicalId,
            'study_name': order.studyName,
            'test_category': order.testCategory,
            'requesting_doctor': order.requestingDoctor,
            'source': order.source,
            'external_lab_name': order.externalLabName,
            'request_date': order.requestDate.toIso8601String(),
            'priority': order.priority.name,
            'status': order.status.name,
            'clinical_indications': order.clinicalIndications,
            'registered_by': order.registeredBy,
            ..._orderToUpdatePayload(order),
          },
        )
        .catchError((_) => null);
  }

  LabStudyOrder? getOrderById(String id) {
    try {
      return _orders.firstWhere((o) => o.id == id || o.requestCode == id);
    } catch (_) {
      return null;
    }
  }

  void acceptRequest(String id) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx != -1) {
      final cur = _orders[idx];
      _orders[idx] = cur.copyWith(
        status: LabStudyStatus.aceptado,
        statusTimeline: [...cur.statusTimeline, 'Aceptado por personal de laboratorio (${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')})'],
      );
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  void markInProcess(String id) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx != -1) {
      final cur = _orders[idx];
      _orders[idx] = cur.copyWith(
        status: LabStudyStatus.enProceso,
        processedDate: DateTime.now(),
        statusTimeline: [...cur.statusTimeline, 'Marcado en proceso analítico'],
      );
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  void saveResultsDraft(String id, List<LabParameterItem> params, {String? registeredBy}) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx != -1) {
      final cur = _orders[idx];
      _orders[idx] = cur.copyWith(
        parameters: params,
        registeredBy: registeredBy ?? cur.registeredBy ?? 'Tec. Manuel González',
        statusTimeline: [...cur.statusTimeline, 'Borrador de parámetros guardado'],
      );
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  void sendToValidation(String id, List<LabParameterItem> params, {String? registeredBy}) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx != -1) {
      final cur = _orders[idx];
      _orders[idx] = cur.copyWith(
        parameters: params,
        status: LabStudyStatus.pendienteValidacion,
        registeredBy: registeredBy ?? cur.registeredBy ?? 'Tec. Manuel González',
        statusTimeline: [...cur.statusTimeline, 'Enviado a revisión y validación de calidad'],
      );
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  void updateChecklist(String id, LabValidationChecklist checklist) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx != -1) {
      _orders[idx] = _orders[idx].copyWith(checklist: checklist);
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  void validateAndPublish(String id, String validatorName) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx != -1) {
      final cur = _orders[idx];
      _orders[idx] = cur.copyWith(
        status: LabStudyStatus.validado,
        validatedBy: validatorName,
        validatedAt: DateTime.now(),
        statusTimeline: [...cur.statusTimeline, 'Validado por $validatorName y publicado al expediente clínico'],
      );
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  void returnForCorrection(String id, String reason) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx != -1) {
      final cur = _orders[idx];
      _orders[idx] = cur.copyWith(
        status: LabStudyStatus.observado,
        hasIncident: true,
        incidentSummary: 'Devuelto: $reason',
        statusTimeline: [...cur.statusTimeline, 'Devuelto para corrección: $reason'],
      );
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  void rectifyPublishedResult(String id, String reason, List<LabParameterItem> newParams, String modifier) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx != -1) {
      final cur = _orders[idx];
      final version = LabCorrectionVersion(
        versionNumber: cur.versions.length + 1,
        modifiedAt: DateTime.now(),
        modifiedBy: modifier,
        reason: reason,
        changesSummary: 'Modificación auditada de parámetros analíticos.',
      );

      _orders[idx] = cur.copyWith(
        parameters: newParams,
        versions: [...cur.versions, version],
        statusTimeline: [...cur.statusTimeline, 'Rectificación versión #${version.versionNumber} por $modifier ($reason)'],
      );
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  void addDocument(String id, LabDocumentItem document) {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx != -1) {
      final cur = _orders[idx];
      _orders[idx] = cur.copyWith(
        documents: [...cur.documents, document],
        statusTimeline: [...cur.statusTimeline, 'Documento cargado: ${document.fileName}'],
      );
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  void updateDocumentStatus(String studyId, String docId, String status, String? reason) {
    final idx = _orders.indexWhere((o) => idMatch(o, studyId));
    if (idx != -1) {
      final cur = _orders[idx];
      final updatedDocs = cur.documents.map((d) {
        if (d.id == docId) {
          return d.copyWith(status: status, rejectionReason: reason);
        }
        return d;
      }).toList();

      _orders[idx] = cur.copyWith(
        documents: updatedDocs,
        statusTimeline: [...cur.statusTimeline, 'Estado documento $docId: $status'],
      );
      _syncOrderUpdate(_orders[idx]);
      notifyListeners();
    }
  }

  bool idMatch(LabStudyOrder o, String query) => o.id == query || o.requestCode == query;

  void registerAuthorizedManualReception({
    required String patientName,
    required String patientClinicalId,
    required String studyName,
    required String testCategory,
    required String source,
    required String externalLabName,
    required LabRequestPriority priority,
    required String clinicalIndications,
    required String registeredBy,
  }) {
    final newId = 'lab_${DateTime.now().millisecondsSinceEpoch}';
    final newCode = 'SOL-2026-${(800 + _orders.length + 1).toString().padLeft(4, '0')}';

    final order = LabStudyOrder(
      id: newId,
      requestCode: newCode,
      patientId: 'pat_man_${newId.substring(newId.length - 4)}',
      patientName: patientName,
      patientClinicalId: patientClinicalId,
      studyName: studyName,
      testCategory: testCategory,
      requestingDoctor: 'Recepción Externa Autorizada',
      source: source,
      externalLabName: externalLabName,
      requestDate: DateTime.now(),
      priority: priority,
      status: LabStudyStatus.recibido,
      clinicalIndications: clinicalIndications,
      registeredBy: registeredBy,
      statusTimeline: [
        'Recepción manual registrada por $registeredBy (Procedencia: $source - $externalLabName)',
      ],
    );

    _orders.insert(0, order);
    _syncOrderCreate(order);
    notifyListeners();
  }

  void addIncident(LabIncidentItem incident) {
    _incidents.insert(0, incident);
    final idx = _orders.indexWhere((o) => o.requestCode == incident.studyCode);
    if (idx != -1) {
      _orders[idx] = _orders[idx].copyWith(hasIncident: true, incidentSummary: incident.title);
      _syncOrderUpdate(_orders[idx]);
    }
    _apiClient
        .post(
          ApiEndpoints.labIncidents,
          body: {
            'id': incident.id,
            'study_code': incident.studyCode,
            'title': incident.title,
            'description': incident.description,
            'created_by': incident.createdBy,
            'assigned_to': incident.assignedTo,
            'status': incident.status,
          },
        )
        .catchError((_) => null);
    notifyListeners();
  }

  void resolveIncident(String incidentId, String resolutionNotes) {
    final idx = _incidents.indexWhere((i) => i.id == incidentId);
    if (idx != -1) {
      _incidents[idx] = _incidents[idx].copyWith(
        status: 'Resuelta',
        resolutionNotes: resolutionNotes,
        resolvedAt: DateTime.now(),
      );
      _apiClient
          .put(
            ApiEndpoints.resolveLabIncident(incidentId),
            body: {
              'status': 'Resuelta',
              'resolution_notes': resolutionNotes,
            },
          )
          .catchError((_) => null);
      notifyListeners();
    }
  }

  void _initializeIncidents() {
    _incidents.addAll([
      LabIncidentItem(
        id: 'INC-2026-001',
        studyCode: 'SOL-2026-0819',
        title: 'Muestra hemolizada en tubo heparinizado',
        description: 'Tubo de gasometría arterial presenta hemólisis grado 3 que altera medición de potasio y pO2. Se requiere nueva toma.',
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
        createdBy: 'Tec. Manuel González',
        assignedTo: 'Enfermería Piso 3 / Dra. Valenzuela',
        status: 'Abierta',
      ),
      LabIncidentItem(
        id: 'INC-2026-002',
        studyCode: 'SOL-2026-0824',
        title: 'Documento PDF ilegible - datos truncados',
        description: 'El informe importado del escáner externo tiene baja resolución (100 dpi) y el nombre del paciente no es legible.',
        createdAt: DateTime.now().subtract(const Duration(hours: 5)),
        createdBy: 'Tec. Manuel González',
        assignedTo: 'Recepción Central',
        status: 'En revisión',
      ),
    ]);
  }

  void _initializeOrders() {
    // 12 Pendientes (recibidas o aceptadas)
    final pendingList = [
      LabStudyOrder(
        id: 'lab_001',
        requestCode: 'SOL-2026-0812',
        patientId: 'pat_001',
        patientName: 'Carlos Morales Mendoza',
        patientClinicalId: 'HC-2024-0012',
        studyName: 'Gasometría Arterial en Reposo',
        testCategory: 'Gasometría',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(minutes: 25)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.recibido,
        clinicalIndications: 'Exacerbación EPOC tipo B. Evaluar retención de CO2 y acidosis respiratoria con O2 a 2L.',
        statusTimeline: ['Solicitud creada por Dra. Valenzuela'],
      ),
      LabStudyOrder(
        id: 'lab_002',
        requestCode: 'SOL-2026-0813',
        patientId: 'pat_002',
        patientName: 'Ana María Valenzuela',
        patientClinicalId: 'HC-2024-0034',
        studyName: 'Proteína C Reactiva Ultra (PCR)',
        testCategory: 'Inmunología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(minutes: 40)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.aceptado,
        clinicalIndications: 'Sospecha de sobreinfección bronquial. Control evolutivo.',
        statusTimeline: ['Solicitud creada por Dra. Valenzuela', 'Aceptada por Tec. M. González'],
      ),
      LabStudyOrder(
        id: 'lab_003',
        requestCode: 'SOL-2026-0814',
        patientId: 'pat_003',
        patientName: 'Elena Ramos Soto',
        patientClinicalId: 'HC-2024-0056',
        studyName: 'Hemograma Completo y Plaquetas',
        testCategory: 'Hematología',
        requestingDoctor: 'Dr. Roberto Mendoza',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 1)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.recibido,
        clinicalIndications: 'Evaluación de leucocitosis y eosinofilia en asma severa.',
        statusTimeline: ['Solicitud emitida por Dr. Mendoza'],
      ),
      LabStudyOrder(
        id: 'lab_004',
        requestCode: 'SOL-2026-0815',
        patientId: 'pat_004',
        patientName: 'Jorge Silva Araya',
        patientClinicalId: 'HC-2024-0078',
        studyName: 'Cultivo de Esputo y Antibiograma',
        testCategory: 'Microbiología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 1, minutes: 20)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.aceptado,
        clinicalIndications: 'Esputo mucopurulento en bronquiectasias. Buscar Pseudomonas aeruginosa.',
        statusTimeline: ['Solicitud creada', 'Aceptada en bacteriología'],
      ),
      LabStudyOrder(
        id: 'lab_005',
        requestCode: 'SOL-2026-0816',
        patientId: 'pat_005',
        patientName: 'Marta Delgado Cruz',
        patientClinicalId: 'HC-2024-0090',
        studyName: 'Dímero D Cuantitativo',
        testCategory: 'Hematología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 1, minutes: 45)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.recibido,
        clinicalIndications: 'Disnea súbita y taquicardia. Regla de Wells moderada.',
        statusTimeline: ['Solicitud de urgencia generada'],
      ),
      LabStudyOrder(
        id: 'lab_006',
        requestCode: 'SOL-2026-0817',
        patientId: 'pat_006',
        patientName: 'Francisco Herrera',
        patientClinicalId: 'HC-2024-0102',
        studyName: 'Perfil Bioquímico Hepático y Renal',
        testCategory: 'Bioquímica',
        requestingDoctor: 'Recepción Manual Externa',
        source: 'Recepción Manual Externa',
        externalLabName: 'Laboratorio AndesLab Bioquímica',
        requestDate: DateTime.now().subtract(const Duration(hours: 2)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.aceptado,
        clinicalIndications: 'Ajuste de dosis de teofilina y antibióticos.',
        statusTimeline: ['Recepción manual externa autorizada'],
      ),
      LabStudyOrder(
        id: 'lab_007',
        requestCode: 'SOL-2026-0818',
        patientId: 'pat_007',
        patientName: 'Lucía Benítez Mora',
        patientClinicalId: 'HC-2024-0114',
        studyName: 'Procalcitonina Cuantitativa (PCT)',
        testCategory: 'Inmunología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 2, minutes: 15)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.recibido,
        clinicalIndications: 'Sospecha de sepsis respiratoria de foco pulmonar.',
        statusTimeline: ['Solicitud de urgencia emitida'],
      ),
      LabStudyOrder(
        id: 'lab_008',
        requestCode: 'SOL-2026-0819',
        patientId: 'pat_008',
        patientName: 'Roberto Fuentes Soto',
        patientClinicalId: 'HC-2024-0126',
        studyName: 'Gasometría Arterial y Lactato',
        testCategory: 'Gasometría',
        requestingDoctor: 'Dr. Roberto Mendoza',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 3)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.recibido,
        clinicalIndications: 'Insuficiencia respiratoria aguda.',
        hasIncident: true,
        incidentSummary: 'Muestra hemolizada en tubo heparinizado',
        statusTimeline: ['Solicitud recibida', 'Observación: hemólisis en muestra'],
      ),
      LabStudyOrder(
        id: 'lab_009',
        requestCode: 'SOL-2026-0820',
        patientId: 'pat_009',
        patientName: 'Rosa María Pino',
        patientClinicalId: 'HC-2024-0138',
        studyName: 'Inmunoglobulina E Total (IgE)',
        testCategory: 'Inmunología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 3, minutes: 30)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.aceptado,
        clinicalIndications: 'Fenotipificación asma eosinofílica alérgica.',
        statusTimeline: ['Solicitud creada', 'Aceptada en serología'],
      ),
      LabStudyOrder(
        id: 'lab_010',
        requestCode: 'SOL-2026-0821',
        patientId: 'pat_010',
        patientName: 'Tomás Vargas Peña',
        patientClinicalId: 'HC-2024-0150',
        studyName: 'Electrolitos Plasmáticos (ELP)',
        testCategory: 'Bioquímica',
        requestingDoctor: 'Dr. Roberto Mendoza',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 4)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.recibido,
        clinicalIndications: 'Monitoreo de diuréticos en cor pulmonale.',
        statusTimeline: ['Solicitud recibida'],
      ),
      LabStudyOrder(
        id: 'lab_011',
        requestCode: 'SOL-2026-0822',
        patientId: 'pat_011',
        patientName: 'Carmen Gloria Ortiz',
        patientClinicalId: 'HC-2024-0162',
        studyName: 'Baciloscopía Seriada (BK)',
        testCategory: 'Microbiología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 4, minutes: 20)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.aceptado,
        clinicalIndications: 'Pérdida de peso, tos crónica productiva. Descarte TBC.',
        statusTimeline: ['Muestra 1 recibida', 'Aceptada en laboratorio de micobacterias'],
      ),
      LabStudyOrder(
        id: 'lab_012',
        requestCode: 'SOL-2026-0823',
        patientId: 'pat_012',
        patientName: 'Ignacio Palma Ruiz',
        patientClinicalId: 'HC-2024-0174',
        studyName: 'Coagulación y Fibrinógeno',
        testCategory: 'Hematología',
        requestingDoctor: 'Recepción Manual Externa',
        source: 'Recepción Manual Externa',
        externalLabName: 'Laboratorio San Borja',
        requestDate: DateTime.now().subtract(const Duration(hours: 4, minutes: 50)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.recibido,
        clinicalIndications: 'Preoperatorio broncoscopía rígida.',
        statusTimeline: ['Recepción de derivación externa autorizada'],
      ),
    ];

    // 8 En proceso
    final inProcessList = [
      LabStudyOrder(
        id: 'lab_013',
        requestCode: 'SOL-2026-0801',
        patientId: 'pat_001',
        patientName: 'Carlos Morales Mendoza',
        patientClinicalId: 'HC-2024-0012',
        studyName: 'Gasometría Arterial en Ejercicio',
        testCategory: 'Gasometría',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 5)),
        sampleDate: DateTime.now().subtract(const Duration(hours: 2)),
        processedDate: DateTime.now().subtract(const Duration(minutes: 45)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.enProceso,
        clinicalIndications: 'Desaturación con marcha de 6 minutos.',
        registeredBy: 'Tec. Manuel González',
        parameters: const [
          LabParameterItem(id: 'p1', name: 'pH Arterial', value: '7.34', unit: 'pH', referenceRange: '7.35 - 7.45', isOutOfRange: true, observation: 'Acidosis leve'),
          LabParameterItem(id: 'p2', name: 'PaO2', value: '62.0', unit: 'mmHg', referenceRange: '80.0 - 100.0', isOutOfRange: true, observation: 'Hipoxemia moderada'),
        ],
        statusTimeline: ['Aceptada', 'Procesando en analizador ABL800'],
      ),
      LabStudyOrder(
        id: 'lab_014',
        requestCode: 'SOL-2026-0802',
        patientId: 'pat_002',
        patientName: 'Ana María Valenzuela',
        patientClinicalId: 'HC-2024-0034',
        studyName: 'Antibiograma Automatizado VITEK',
        testCategory: 'Microbiología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 6)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.enProceso,
        clinicalIndications: 'Sensibilidad antibiótica cultivo esputo.',
        registeredBy: 'Tec. Manuel González',
        statusTimeline: ['Inoculación en tarjeta VITEK-2 AST'],
      ),
      LabStudyOrder(
        id: 'lab_015',
        requestCode: 'SOL-2026-0803',
        patientId: 'pat_003',
        patientName: 'Elena Ramos Soto',
        patientClinicalId: 'HC-2024-0056',
        studyName: 'Panel Inmunoalergia Phadiatop',
        testCategory: 'Inmunología',
        requestingDoctor: 'Dr. Roberto Mendoza',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 6, minutes: 30)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.enProceso,
        clinicalIndications: 'Alergenos inhalatorios respiratorios.',
        registeredBy: 'Tec. Manuel González',
        statusTimeline: ['Carga en equipo ImmunoCAP'],
      ),
      LabStudyOrder(
        id: 'lab_016',
        requestCode: 'SOL-2026-0804',
        patientId: 'pat_004',
        patientName: 'Jorge Silva Araya',
        patientClinicalId: 'HC-2024-0078',
        studyName: 'Recuento Celular en Líquido Pleural',
        testCategory: 'Citología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 7)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.enProceso,
        clinicalIndications: 'Derrame pleural derecho. Descarte empiema.',
        registeredBy: 'Tec. Manuel González',
        statusTimeline: ['Cámara de Neubauer en lectura'],
      ),
      LabStudyOrder(
        id: 'lab_017',
        requestCode: 'SOL-2026-0805',
        patientId: 'pat_005',
        patientName: 'Marta Delgado Cruz',
        patientClinicalId: 'HC-2024-0090',
        studyName: 'Troponina I de Alta Sensibilidad',
        testCategory: 'Bioquímica',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 7, minutes: 20)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.enProceso,
        clinicalIndications: 'Sobrecarga de ventrículo derecho.',
        registeredBy: 'Tec. Manuel González',
        statusTimeline: ['Centrifugado e ingresado a Cobas e411'],
      ),
      LabStudyOrder(
        id: 'lab_018',
        requestCode: 'SOL-2026-0806',
        patientId: 'pat_006',
        patientName: 'Francisco Herrera',
        patientClinicalId: 'HC-2024-0102',
        studyName: 'Alfa-1 Antitripsina en Suero',
        testCategory: 'Bioquímica',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 8)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.enProceso,
        clinicalIndications: 'Enfisema de inicio precoz en no fumador.',
        registeredBy: 'Tec. Manuel González',
        statusTimeline: ['Inmunonefelometría en proceso'],
      ),
      LabStudyOrder(
        id: 'lab_019',
        requestCode: 'SOL-2026-0807',
        patientId: 'pat_007',
        patientName: 'Lucía Benítez Mora',
        patientClinicalId: 'HC-2024-0114',
        studyName: 'Sedimento Urinario y Proteinuria',
        testCategory: 'Bioquímica',
        requestingDoctor: 'Dr. Roberto Mendoza',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 8, minutes: 30)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.enProceso,
        clinicalIndications: 'Evaluación vasculitis sistémica ANCA.',
        registeredBy: 'Tec. Manuel González',
        statusTimeline: ['Microscopía de orina en curso'],
      ),
      LabStudyOrder(
        id: 'lab_020',
        requestCode: 'SOL-2026-0808',
        patientId: 'pat_008',
        patientName: 'Roberto Fuentes Soto',
        patientClinicalId: 'HC-2024-0126',
        studyName: 'Fórmula Leucocitaria Diferencial',
        testCategory: 'Hematología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 9)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.enProceso,
        clinicalIndications: 'Frotis de sangre periférica por neutrofilia.',
        registeredBy: 'Tec. Manuel González',
        statusTimeline: ['Tinción May-Grünwald Giemsa'],
      ),
    ];

    // 5 Por validar (con parámetros estructurados listos para revisión y validación)
    final pendingValidationList = [
      LabStudyOrder(
        id: 'lab_021',
        requestCode: 'SOL-2026-0791',
        patientId: 'pat_001',
        patientName: 'Carlos Morales Mendoza',
        patientClinicalId: 'HC-2024-0012',
        studyName: 'Gasometría Arterial basal FiO2 21%',
        testCategory: 'Gasometría',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 10)),
        sampleDate: DateTime.now().subtract(const Duration(hours: 3)),
        processedDate: DateTime.now().subtract(const Duration(hours: 1)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.pendienteValidacion,
        clinicalIndications: 'Control post broncodilatador.',
        registeredBy: 'Tec. Manuel González',
        parameters: const [
          LabParameterItem(id: 'p1', name: 'pH', value: '7.36', unit: 'pH', referenceRange: '7.35 - 7.45', isOutOfRange: false),
          LabParameterItem(id: 'p2', name: 'PaO2', value: '64.5', unit: 'mmHg', referenceRange: '80.0 - 100.0', isOutOfRange: true, observation: 'Insuficiencia resp. global'),
          LabParameterItem(id: 'p3', name: 'PaCO2', value: '52.1', unit: 'mmHg', referenceRange: '35.0 - 45.0', isOutOfRange: true, observation: 'Hipercapnia crónica'),
          LabParameterItem(id: 'p4', name: 'HCO3-', value: '28.4', unit: 'mmol/L', referenceRange: '22.0 - 26.0', isOutOfRange: true, observation: 'Compensación renal'),
          LabParameterItem(id: 'p5', name: 'SatO2', value: '89.2', unit: '%', referenceRange: '95.0 - 100.0', isOutOfRange: true),
        ],
        documents: [
          LabDocumentItem(
            id: 'doc_001',
            fileName: 'Gasometria_Arterial_Morales_Carlos.pdf',
            fileSize: '412 KB',
            format: 'PDF',
            uploadedAt: DateTime.now().subtract(const Duration(hours: 1)),
            uploadedBy: 'Tec. Manuel González',
            status: 'Pendiente de revisión',
          ),
        ],
        checklist: const LabValidationChecklist(
          isPatientMatchVerified: true,
          isRequiredParamsComplete: true,
          areValuesAndUnitsCoherent: true,
          isRefRangeAccurate: true,
          isAttachedDocMatched: true,
          isFormatValid: true,
          areTechnicalNotesIncluded: false, // 6/7 completed
        ),
        statusTimeline: ['Procesado', 'Enviado a revisión de calidad'],
      ),
      LabStudyOrder(
        id: 'lab_022',
        requestCode: 'SOL-2026-0792',
        patientId: 'pat_002',
        patientName: 'Ana María Valenzuela',
        patientClinicalId: 'HC-2024-0034',
        studyName: 'Proteína C Reactiva y VHS',
        testCategory: 'Inmunología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 11)),
        sampleDate: DateTime.now().subtract(const Duration(hours: 4)),
        processedDate: DateTime.now().subtract(const Duration(hours: 2)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.pendienteValidacion,
        clinicalIndications: 'Respuesta clínica a corticoides.',
        registeredBy: 'Tec. Manuel González',
        parameters: const [
          LabParameterItem(id: 'p1', name: 'Proteína C Reactiva', value: '18.4', unit: 'mg/L', referenceRange: '< 5.0', isOutOfRange: true, observation: 'Elevación moderada'),
          LabParameterItem(id: 'p2', name: 'Velocidad de Sedimentación (VHS)', value: '38', unit: 'mm/h', referenceRange: '0 - 20', isOutOfRange: true),
        ],
        checklist: const LabValidationChecklist(
          isPatientMatchVerified: true,
          isRequiredParamsComplete: true,
          areValuesAndUnitsCoherent: true,
          isRefRangeAccurate: true,
          isAttachedDocMatched: true,
          isFormatValid: true,
          areTechnicalNotesIncluded: true,
        ),
        statusTimeline: ['Registrado', 'Pendiente de firma validada'],
      ),
      LabStudyOrder(
        id: 'lab_023',
        requestCode: 'SOL-2026-0793',
        patientId: 'pat_003',
        patientName: 'Elena Ramos Soto',
        patientClinicalId: 'HC-2024-0056',
        studyName: 'Hemograma Automatizado 5 Poblaciones',
        testCategory: 'Hematología',
        requestingDoctor: 'Dr. Roberto Mendoza',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 12)),
        sampleDate: DateTime.now().subtract(const Duration(hours: 4)),
        processedDate: DateTime.now().subtract(const Duration(hours: 2)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.pendienteValidacion,
        clinicalIndications: 'Control mensual.',
        registeredBy: 'Tec. Manuel González',
        parameters: const [
          LabParameterItem(id: 'p1', name: 'Leucocitos Totales', value: '11200', unit: '/uL', referenceRange: '4500 - 10000', isOutOfRange: true),
          LabParameterItem(id: 'p2', name: 'Eosinófilos Absolutos', value: '680', unit: '/uL', referenceRange: '50 - 350', isOutOfRange: true, observation: 'Eosinofilia periférica'),
          LabParameterItem(id: 'p3', name: 'Hemoglobina', value: '13.8', unit: 'g/dL', referenceRange: '12.0 - 15.5', isOutOfRange: false),
          LabParameterItem(id: 'p4', name: 'Plaquetas', value: '265000', unit: '/uL', referenceRange: '150000 - 400000', isOutOfRange: false),
        ],
        statusTimeline: ['Procesado en Sysmex XN-1000'],
      ),
      LabStudyOrder(
        id: 'lab_024',
        requestCode: 'SOL-2026-0794',
        patientId: 'pat_004',
        patientName: 'Jorge Silva Araya',
        patientClinicalId: 'HC-2024-0078',
        studyName: 'Cultivo Bacteriológico y Antibiograma',
        testCategory: 'Microbiología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'Recepción Manual Externa',
        externalLabName: 'Laboratorio de Referencia Metropolitano',
        requestDate: DateTime.now().subtract(const Duration(hours: 14)),
        sampleDate: DateTime.now().subtract(const Duration(hours: 8)),
        processedDate: DateTime.now().subtract(const Duration(hours: 2)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.pendienteValidacion,
        clinicalIndications: 'Aislamiento de patógeno multirresistente.',
        registeredBy: 'Tec. Manuel González',
        parameters: const [
          LabParameterItem(id: 'p1', name: 'Microorganismo Aislado', value: 'Pseudomonas aeruginosa', unit: 'Cualitativo', referenceRange: 'Flora habitual / Estéril', isNumeric: false, isOutOfRange: true),
          LabParameterItem(id: 'p2', name: 'Recuento de Colonias', value: '> 100,000 UFC/mL', unit: 'UFC/mL', referenceRange: '< 10,000', isNumeric: false, isOutOfRange: true),
          LabParameterItem(id: 'p3', name: 'Ciprofloxacino', value: 'Sensible (MIC <= 0.5)', unit: 'MIC', referenceRange: 'Sensible', isNumeric: false, isOutOfRange: false),
          LabParameterItem(id: 'p4', name: 'Piperacilina / Tazobactam', value: 'Sensible (MIC <= 16)', unit: 'MIC', referenceRange: 'Sensible', isNumeric: false, isOutOfRange: false),
        ],
        statusTimeline: ['Lectura bacteriológica finalizada', 'Pendiente de validación microbiológica'],
      ),
      LabStudyOrder(
        id: 'lab_025',
        requestCode: 'SOL-2026-0795',
        patientId: 'pat_005',
        patientName: 'Marta Delgado Cruz',
        patientClinicalId: 'HC-2024-0090',
        studyName: 'Dímero D Turbidimétrico Cuantitativo',
        testCategory: 'Hematología',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(hours: 15)),
        sampleDate: DateTime.now().subtract(const Duration(hours: 5)),
        processedDate: DateTime.now().subtract(const Duration(hours: 2)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.pendienteValidacion,
        clinicalIndications: 'Descarte de TEP.',
        registeredBy: 'Tec. Manuel González',
        parameters: const [
          LabParameterItem(id: 'p1', name: 'Dímero D', value: '1.85', unit: 'ug/mL FEU', referenceRange: '< 0.50', isOutOfRange: true, observation: 'Valor crítico elevado'),
        ],
        statusTimeline: ['Analizado por método turbidimétrico'],
      ),
    ];

    // Validados y Entregados (Histórico con versiones)
    final historicalList = [
      LabStudyOrder(
        id: 'lab_026',
        requestCode: 'SOL-2026-0750',
        patientId: 'pat_001',
        patientName: 'Carlos Morales Mendoza',
        patientClinicalId: 'HC-2024-0012',
        studyName: 'Gasometría Arterial de Ingreso',
        testCategory: 'Gasometría',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(days: 3)),
        sampleDate: DateTime.now().subtract(const Duration(days: 3)),
        processedDate: DateTime.now().subtract(const Duration(days: 3)),
        priority: LabRequestPriority.urgente,
        status: LabStudyStatus.validado,
        clinicalIndications: 'Ingreso por insuficiencia respiratoria aguda.',
        registeredBy: 'Tec. Manuel González',
        validatedBy: 'Tec. Manuel González',
        validatedAt: DateTime.now().subtract(const Duration(days: 3)),
        parameters: const [
          LabParameterItem(id: 'p1', name: 'pH', value: '7.32', unit: 'pH', referenceRange: '7.35 - 7.45', isOutOfRange: true),
          LabParameterItem(id: 'p2', name: 'PaO2', value: '58.0', unit: 'mmHg', referenceRange: '80.0 - 100.0', isOutOfRange: true),
          LabParameterItem(id: 'p3', name: 'PaCO2', value: '56.0', unit: 'mmHg', referenceRange: '35.0 - 45.0', isOutOfRange: true),
          LabParameterItem(id: 'p4', name: 'HCO3-', value: '29.0', unit: 'mmol/L', referenceRange: '22.0 - 26.0', isOutOfRange: true),
        ],
        versions: [
          LabCorrectionVersion(
            versionNumber: 1,
            modifiedAt: DateTime.now().subtract(const Duration(days: 2)),
            modifiedBy: 'Tec. Manuel González',
            reason: 'Rectificación autorizada: Se corrigió unidad de HCO3 tras revisión de calidad.',
            changesSummary: 'Unidad ajustada a mmol/L.',
          ),
        ],
        statusTimeline: ['Recibido', 'Aceptado', 'En proceso', 'Validado y enviado al expediente médico'],
      ),
      LabStudyOrder(
        id: 'lab_027',
        requestCode: 'SOL-2026-0740',
        patientId: 'pat_002',
        patientName: 'Ana María Valenzuela',
        patientClinicalId: 'HC-2024-0034',
        studyName: 'Perfil Lipídico y Glicemia',
        testCategory: 'Bioquímica',
        requestingDoctor: 'Dra. Camila Valenzuela',
        source: 'MedDetect Interno',
        requestDate: DateTime.now().subtract(const Duration(days: 5)),
        priority: LabRequestPriority.normal,
        status: LabStudyStatus.entregado,
        clinicalIndications: 'Control metabólico comorbilidad.',
        validatedBy: 'Dra. Camila Valenzuela',
        validatedAt: DateTime.now().subtract(const Duration(days: 4)),
        parameters: const [
          LabParameterItem(id: 'p1', name: 'Glicemia en ayunas', value: '98', unit: 'mg/dL', referenceRange: '70 - 100', isOutOfRange: false),
          LabParameterItem(id: 'p2', name: 'Colesterol Total', value: '184', unit: 'mg/dL', referenceRange: '< 200', isOutOfRange: false),
        ],
        statusTimeline: ['Completado y entregado al paciente en portal'],
      ),
    ];

    _orders.addAll(pendingList);
    _orders.addAll(inProcessList);
    _orders.addAll(pendingValidationList);
    _orders.addAll(historicalList);
  }
}
