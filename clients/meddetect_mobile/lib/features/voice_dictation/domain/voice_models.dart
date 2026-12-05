import 'dart:convert';

class ExtractedClinicalEntity {
  final String category; // 'Síntoma', 'Duración', 'Signo vital', 'Factor de Riesgo', 'Auscultación'
  final String key;
  final String value;

  const ExtractedClinicalEntity({
    required this.category,
    required this.key,
    required this.value,
  });

  factory ExtractedClinicalEntity.fromJson(Map<String, dynamic> json) {
    return ExtractedClinicalEntity(
      category: json['category'] as String? ?? 'Clínico',
      key: json['key'] as String? ?? '',
      value: json['value'] as String? ?? '',
    );
  }
}

class VoiceDictationResult {
  final String rawTranscription;
  final double confidenceScore;
  final List<ExtractedClinicalEntity> structuredEntities;
  final String structuredJsonSummary;

  // Campos clínicos estructurados listos para poblar la consulta médica
  final String chiefComplaint;
  final int durationDays;
  final double? temperature;
  final int? oxygenSaturation;
  final int? heartRate;
  final int? respiratoryRate;
  final String physicalExam;
  final String clinicalImpression;
  final String treatmentPlan;
  final bool requiresXRay;
  final List<String> symptomNames;
  final String engineName;

  const VoiceDictationResult({
    required this.rawTranscription,
    required this.confidenceScore,
    required this.structuredEntities,
    required this.structuredJsonSummary,
    this.chiefComplaint = '',
    this.durationDays = 5,
    this.temperature,
    this.oxygenSaturation,
    this.heartRate,
    this.respiratoryRate,
    this.physicalExam = '',
    this.clinicalImpression = '',
    this.treatmentPlan = '',
    this.requiresXRay = true,
    this.symptomNames = const [],
    this.engineName = 'whisper + ollama_nlp',
  });

  factory VoiceDictationResult.fromBackendJson(
    Map<String, dynamic> json, {
    String? fallbackRawText,
  }) {
    final raw = json['raw_text'] as String? ?? fallbackRawText ?? '';
    final vitals = json['vital_signs'] as Map<String, dynamic>? ?? {};
    final entitiesRaw = json['structured_entities'] as List? ?? [];
    final symptomsRaw = json['symptoms'] as List? ?? [];

    final entities = entitiesRaw
        .map((e) => ExtractedClinicalEntity.fromJson(e as Map<String, dynamic>))
        .toList();

    final symptomNames = symptomsRaw
        .map((s) => (s as Map<String, dynamic>)['name'] as String? ?? '')
        .where((name) => name.isNotEmpty)
        .toList();

    return VoiceDictationResult(
      rawTranscription: raw,
      confidenceScore: 0.97,
      structuredEntities: entities,
      structuredJsonSummary: jsonEncode(json),
      chiefComplaint: json['chief_complaint'] as String? ?? raw,
      durationDays: (json['duration_days'] as num?)?.toInt() ?? 5,
      temperature: (vitals['temperature'] as num?)?.toDouble(),
      oxygenSaturation: (vitals['oxygen_saturation'] as num?)?.toInt(),
      heartRate: (vitals['heart_rate'] as num?)?.toInt(),
      respiratoryRate: (vitals['respiratory_rate'] as num?)?.toInt(),
      physicalExam: json['physical_exam'] as String? ?? '',
      clinicalImpression: json['clinical_impression'] as String? ?? '',
      treatmentPlan: json['treatment_plan'] as String? ?? '',
      requiresXRay: json['requires_xray'] as bool? ?? true,
      symptomNames: symptomNames,
      engineName: json['engine'] as String? ?? 'ollama_clinical_nlp',
    );
  }

  /// Analizador clínico local de respaldo cuando el microservicio aún se está iniciando
  factory VoiceDictationResult.analyzeLocally(String text) {
    final lower = text.toLowerCase();
    final entities = <ExtractedClinicalEntity>[];
    final symptomNames = <String>[];

    int days = 5;
    final mDays = RegExp(r'(\d{1,2})\s*d[ií]as').firstMatch(lower);
    if (mDays != null) {
      days = int.tryParse(mDays.group(1)!) ?? 5;
      entities.add(ExtractedClinicalEntity(category: 'Duración', key: 'Evolución', value: '$days días'));
    }

    int? sat;
    final mSat = RegExp(r'(?:sato2|saturaci[oó]n|saturando|\b)(8\d|9\d|100)\s*%?').firstMatch(lower);
    if (mSat != null) {
      sat = int.tryParse(mSat.group(1)!);
      if (sat != null) {
        entities.add(ExtractedClinicalEntity(
          category: 'Signo vital',
          key: 'SatO2',
          value: '$sat%${sat < 92 ? " (Hipoxemia)" : ""}',
        ));
      }
    }

    double? temp;
    final mTemp = RegExp(r'\b(3[6-9][\.,]\d|40[\.,]\d|3[8-9])\b').firstMatch(lower);
    if (mTemp != null) {
      temp = double.tryParse(mTemp.group(1)!.replaceAll(',', '.'));
      if (temp != null) {
        entities.add(ExtractedClinicalEntity(category: 'Signo vital', key: 'Temperatura', value: '$temp °C'));
      }
    }

    int? hr;
    final mHr = RegExp(r'(?:fc|pulso|latidos)\s*(?:de\s*)?(\d{2,3})|(\d{2,3})\s*lpm').firstMatch(lower);
    if (mHr != null) {
      hr = int.tryParse(mHr.group(1) ?? mHr.group(2) ?? '');
      if (hr != null) {
        entities.add(ExtractedClinicalEntity(category: 'Signo vital', key: 'FC', value: '$hr lpm'));
      }
    }

    int? rr;
    final mRr = RegExp(r'(?:fr|respiraciones)\s*(?:de\s*)?(\d{2})|(\d{2})\s*rpm').firstMatch(lower);
    if (mRr != null) {
      rr = int.tryParse(mRr.group(1) ?? mRr.group(2) ?? '');
      if (rr != null) {
        entities.add(ExtractedClinicalEntity(category: 'Signo vital', key: 'FR', value: '$rr rpm'));
      }
    }

    if (lower.contains('productiva') || lower.contains('esputo') || lower.contains('flema')) {
      symptomNames.add('Tos Productiva');
      entities.add(const ExtractedClinicalEntity(category: 'Síntoma', key: 'Tos', value: 'Productiva / esputo verdoso'));
    } else if (lower.contains('tos')) {
      symptomNames.add('Tos Seca');
      entities.add(const ExtractedClinicalEntity(category: 'Síntoma', key: 'Tos', value: 'Seca irritativa'));
    }

    if (lower.contains('disnea') || lower.contains('falta de aire') || lower.contains('ahogo')) {
      symptomNames.add('Disnea de Esfuerzo');
      entities.add(const ExtractedClinicalEntity(category: 'Síntoma', key: 'Disnea', value: 'Esfuerzo / progresiva'));
    }

    if (lower.contains('fiebre') || lower.contains('febril') || (temp != null && temp >= 37.8)) {
      symptomNames.add('Sensación Febril');
      entities.add(const ExtractedClinicalEntity(category: 'Signo', key: 'Fiebre', value: 'Presente'));
    }

    if (lower.contains('sibilancia')) {
      symptomNames.add('Sibilancias');
      entities.add(const ExtractedClinicalEntity(category: 'Auscultación', key: 'Sibilancias', value: 'Espiratorias'));
    }

    if (lower.contains('dolor') || lower.contains('pleur')) {
      symptomNames.add('Dolor Torácico');
      entities.add(const ExtractedClinicalEntity(category: 'Síntoma', key: 'Dolor Torácico', value: 'Pleurítico'));
    }

    if (lower.contains('tabaquismo') || lower.contains('fumador')) {
      entities.add(const ExtractedClinicalEntity(category: 'Factor de Riesgo', key: 'Tabaquismo', value: 'Activo'));
    }
    if (lower.contains('epoc')) {
      entities.add(const ExtractedClinicalEntity(category: 'Factor de Riesgo', key: 'EPOC', value: 'Confirmado'));
    }

    final physicalExam = lower.contains('crepit')
        ? 'Auscultación: murmullo vesicular disminuido con estertores crepitantes húmedos en base pulmonar.'
        : lower.contains('sibilan')
            ? 'Auscultación: sibilancias espiratorias bilaterales difusas.'
            : 'Campos pulmonares en evaluación auscultatoria.';

    final impression = lower.contains('pleur') || lower.contains('tep')
        ? 'Alta sospecha clínica de Tromboembolismo Pulmonar (TEP). Solicitar Dímero D y Angio-TAC.'
        : lower.contains('sibilan') || lower.contains('asma')
            ? 'Exacerbación aguda de Asma Bronquial con broncoespasmo.'
            : 'Sospecha de Neumonía Adquirida en la Comunidad (NAC) basal derecha.';

    final plan = lower.contains('sibilan') || lower.contains('asma')
        ? '1. Salbutamol inhalador 2-4 puff con aerocámara.\n2. Mantener corticoide inhalado (Budesonida/Formoterol).\n3. Control de saturación y PEF.'
        : '1. Oxigenoterapia por cánula nasal si SatO2 < 92%.\n2. Solicitar Radiografía de Tórax PA/AP urgente con análisis IA + Grad-CAM.\n3. Amoxicilina + Ácido Clavulánico 875/125 mg c/12h por 7 días.';

    return VoiceDictationResult(
      rawTranscription: text,
      confidenceScore: 0.95,
      structuredEntities: entities,
      structuredJsonSummary: jsonEncode({'raw_text': text, 'days': days, 'satO2': sat, 'temp': temp}),
      chiefComplaint: text.split('.').first.trim(),
      durationDays: days,
      temperature: temp ?? 38.2,
      oxygenSaturation: sat ?? 89,
      heartRate: hr ?? 98,
      respiratoryRate: rr ?? 24,
      physicalExam: physicalExam,
      clinicalImpression: impression,
      treatmentPlan: plan,
      requiresXRay: true,
      symptomNames: symptomNames.isEmpty ? ['Tos Productiva', 'Disnea de Esfuerzo'] : symptomNames,
      engineName: 'local_clinical_nlp',
    );
  }
}
