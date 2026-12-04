enum LabTestType {
  bloodGas, // Gasometría Arterial
  hemogram, // Hemograma Completo
  inflammatoryMarkers, // PCR, Dímero D, Procalcitonina
  sputumCulture, // Cultivo de esputo
  other;

  String get displayName {
    switch (this) {
      case LabTestType.bloodGas:
        return 'Gasometría Arterial';
      case LabTestType.hemogram:
        return 'Hemograma Completo';
      case LabTestType.inflammatoryMarkers:
        return 'Marcadores Inflamatorios';
      case LabTestType.sputumCulture:
        return 'Cultivo y Antibiograma de Esputo';
      case LabTestType.other:
        return 'Otros Exámenes';
    }
  }
}

class LabParameter {
  final String name;
  final double value;
  final String unit;
  final double minRef;
  final double maxRef;
  final bool isCritical;

  const LabParameter({
    required this.name,
    required this.value,
    required this.unit,
    required this.minRef,
    required this.maxRef,
    this.isCritical = false,
  });

  bool get isOutOfRange => value < minRef || value > maxRef;
  bool get isHigh => value > maxRef;
  bool get isLow => value < minRef;
}

class LaboratoryReport {
  final String id;
  final String patientId;
  final String patientName;
  final LabTestType testType;
  final DateTime sampleDate;
  final String laboratorySource; // e.g., 'Laboratorio Central de Urgencia'
  final String? attachedPdfName;
  final List<LabParameter> parameters;
  final String clinicalObservation;
  final bool isVerifiedByDoctor;

  const LaboratoryReport({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.testType,
    required this.sampleDate,
    required this.laboratorySource,
    this.attachedPdfName,
    required this.parameters,
    required this.clinicalObservation,
    this.isVerifiedByDoctor = true,
  });
}
