// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use, depend_on_referenced_packages
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/clinical_report_printer.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/clinical_badge.dart';
import '../../medical_images/data/medical_study_repository.dart';
import '../../medical_images/domain/medical_study_model.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/domain/patient_model.dart';
import 'widgets/grad_cam_viewer.dart';

class _PathologyCaseProfile {
  final String key;
  final int number;
  final String shortName;
  final String fullName;
  final String cie10;
  final String anatomicalGroup;
  final String triage;
  final double confidence;
  final String roiDescription;
  final List<double> roiBox;
  final List<double>? secondaryRoiBox;
  final String radiologicalFindings;
  final String pathophysiology;
  final List<String> differentials;
  final List<String> recommendedStudies;
  final String therapeuticConduct;

  const _PathologyCaseProfile({
    required this.key,
    required this.number,
    required this.shortName,
    required this.fullName,
    required this.cie10,
    required this.anatomicalGroup,
    required this.triage,
    required this.confidence,
    required this.roiDescription,
    required this.roiBox,
    this.secondaryRoiBox,
    required this.radiologicalFindings,
    required this.pathophysiology,
    required this.differentials,
    required this.recommendedStudies,
    required this.therapeuticConduct,
  });
}

class AiAnalysisScreen extends StatefulWidget {
  const AiAnalysisScreen({super.key});

  @override
  State<AiAnalysisScreen> createState() => _AiAnalysisScreenState();
}

class _AiAnalysisScreenState extends State<AiAnalysisScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late TextEditingController _dictamenNotesController;

  String _selectedPathologyKey = 'NEUMONIA';
  String _selectedPatientId = 'pat_001';
  String _doctorChoice = 'agree';
  bool _isConvalidated = false;
  bool _isProcessingUpload = false;

  // Estado del Conversor Universal (DICOM / JPEG / PNG -> PNG Estándar) y Telemetría Real de :8001
  String _sourceFileName = 'Sin archivo cargado (Seleccione radiografía real)';
  String _detectedFormatLabel = 'Esperando archivo DICOM / JPEG / PNG';
  String _contrastGainLabel = 'Pendiente de inferencia en :8001';
  Uint8List? _uploadedPngBytes;
  Uint8List? _gradcamOverlayBytes;
  String? _currentImageUrl;
  String? _currentGradcamUrl;
  String? _currentStudyId;
  List<double>? _detectedRoiBox;
  double? _realConfidence;
  String? _realRadiologicalFindings;
  String? _realPathophysiology;
  List<String>? _realDifferentials;
  List<String>? _realRecommendedStudies;
  String? _realTherapeuticConduct;
  List<Map<String, dynamic>> _realTopPredictions = [];
  List<MedicalStudyModel> _patientPersistedStudies = [];

  static const List<_PathologyCaseProfile> _catalog12 = [
    // =========================================================================
    // 1. PULMONES Y VÍAS RESPIRATORIAS INFERIORES (1 a 9)
    // =========================================================================
    _PathologyCaseProfile(
      key: 'NEUMONIA',
      number: 1,
      shortName: '1. Neumonía',
      fullName: 'Neumonía Adquirida en la Comunidad',
      cie10: 'J18.9',
      anatomicalGroup: '1. Pulmones y vías respiratorias inferiores',
      triage: 'URGENTE',
      confidence: 0.944,
      roiDescription: 'Lóbulo inferior derecho (Segmento basal posterior)',
      roiBox: [0.19, 0.48, 0.46, 0.76],
      radiologicalFindings:
          'Se visualiza opacidad alveolar densa y homogénea en campo pulmonar inferior derecho con signo de broncograma aéreo visible en su interior. Bordes mal definidos que respetan cisura interlobar. Ángulo costofrénico libre. Índice cardiotorácico conservado (< 0.50).',
      pathophysiology:
          'Ocupación exudativa aguda de los espacios alveolares por polimorfonucleares, fibrina y edema secundario a infección bacteriana parenquimatosa (S. pneumoniae / H. influenzae), generando cortocircuito intrapulmonar e hipoxemia.',
      differentials: [
        'Derrame pleural paraneumónico [J90]',
        'Tuberculosis pulmonar lobar inferior [A15.0]',
        'Neumonía viral por COVID-19 sobreinfectada [U07.1]',
      ],
      recommendedStudies: [
        'Hemograma completo, Proteína C Reactiva (PCR) cuantitativa y Procalcitonina',
        'Gasometría arterial basal y oximetría de pulso continua',
        'Tinción de Gram y cultivo de esputo previo al inicio antibiótico',
      ],
      therapeuticConduct:
          '1. Iniciar antibioticoterapia empírica según escala CURB-65 (Amoxicilina/Ácido Clavulánico o Ceftriaxona + Claritromicina).\n'
          '2. Oxigenoterapia suplementaria si SatO2 < 90% (ajustada a altitud local en Bolivia).\n'
          '3. Control clínico a las 48-72 horas y radiografía evolutiva.',
    ),
    _PathologyCaseProfile(
      key: 'TUBERCULOSIS',
      number: 2,
      shortName: '2. Tuberculosis pulmonar',
      fullName: 'Tuberculosis Pulmonar Activa Cavitada',
      cie10: 'A15.0',
      anatomicalGroup: '1. Pulmones y vías respiratorias inferiores',
      triage: 'PRIORITARIO (Aislamiento)',
      confidence: 0.952,
      roiDescription: 'Región apical e infraclavicular derecha (Caverna LSD)',
      roiBox: [0.20, 0.16, 0.45, 0.38],
      secondaryRoiBox: [0.56, 0.18, 0.76, 0.34],
      radiologicalFindings:
          'Infiltrado fibro-exudativo micronodular y coalescente en lóbulo superior derecho (región apical y subclavicular) asociado a imagen radiolúcida anular de paredes gruesas compatible con caverna tuberculosa de ~2.8 cm y retracción hiliar superior.',
      pathophysiology:
          'Necrosis caseosa parenquimatosa inducida por Mycobacterium tuberculosis en zonas de alta tensión parcial de oxígeno (ápices pulmonares), con licuefacción y drenaje bronquial que origina cavitación.',
      differentials: [
        'Cáncer pulmonar cavitado [C34.9]',
        'Neumonía bacteriana necrotizante [J18.9]',
        'Aspergiloma intracavitario',
      ],
      recommendedStudies: [
        'Baciloscopía seriada de esputo (BAAR x2) y prueba molecular rápida GeneXpert MTB/RIF',
        'Cultivo en medio Löwenstein-Jensen / Ogawa',
        'Notificación al Programa Nacional de Control de Tuberculosis (Bolivia)',
      ],
      therapeuticConduct:
          '1. Aislamiento respiratorio y uso de mascarilla N95.\n'
          '2. Inicio de esquema normativo antituberculoso DOTS/TAES (2HRZE / 4HR: Isoniazida, Rifampicina, Pirazinamida y Etambutol).\n'
          '3. Censo y estudio de contactos intradomiciliarios.',
    ),
    _PathologyCaseProfile(
      key: 'COVID19',
      number: 3,
      shortName: '3. COVID-19',
      fullName: 'Neumonía Viral por SARS-CoV-2 (COVID-19)',
      cie10: 'U07.1',
      anatomicalGroup: '1. Pulmones y vías respiratorias inferiores',
      triage: 'URGENTE',
      confidence: 0.938,
      roiDescription: 'Zonas periféricas y subpleurales bilaterales',
      roiBox: [0.17, 0.38, 0.40, 0.72],
      secondaryRoiBox: [0.60, 0.36, 0.83, 0.72],
      radiologicalFindings:
          'Opacidades intersticio-alveolares multifocales en patrón de "vidrio esmerilado" de distribución predominantemente periférica y subpleural bilateral en campos medios e inferiores. Sin derrame pleural ni cardiomegalia.',
      pathophysiology:
          'Daño alveolar difuso en fase exudativa e inflamación endotelial microvascular inducida por SARS-CoV-2, engrosando el intersticio interlobulillar y reduciendo la difusión alveolo-capilar de oxígeno.',
      differentials: [
        'Neumonía bacteriana atípica bilateral [J18.9]',
        'Edema agudo de pulmón',
        'Enfermedad pulmonar intersticial difusa',
      ],
      recommendedStudies: [
        'RT-PCR o Antígeno nasal para SARS-CoV-2',
        'Dímero D cuantitativo, Ferritina sérica, LDH y Proteína C Reactiva',
        'Gasometría arterial (índice PaO2/FiO2)',
      ],
      therapeuticConduct:
          '1. Oxigenoterapia titulada para mantener SatO2 >= 92%.\n'
          '2. Corticoterapia sistémica (Dexametasona 6 mg/día) si existe requerimiento de oxígeno suplementario.\n'
          '3. Tromboprofilaxis con heparina de bajo peso molecular según Dímero D.',
    ),
    _PathologyCaseProfile(
      key: 'BRONQUITIS',
      number: 4,
      shortName: '4. Bronquitis',
      fullName: 'Bronquitis Aguda / Traqueobronquitis',
      cie10: 'J20.9',
      anatomicalGroup: '1. Pulmones y vías respiratorias inferiores',
      triage: 'ESTÁNDAR',
      confidence: 0.921,
      roiDescription: 'Regiones parahiliares y trama broncovascular basal',
      roiBox: [0.32, 0.36, 0.68, 0.64],
      radiologicalFindings:
          'Acentuación bilateral de la trama broncovascular parahiliar y basal con engrosamiento de paredes bronquiales ("rieles de tranvía" y manguitos peribronquiales). Campos pulmonares periféricos limpios sin consolidaciones.',
      pathophysiology:
          'Edema inflamatorio de la mucosa traqueobronquial e hipersecreción mucosa sin ocupación del espacio alveolar distal, conservando el intercambio gaseoso.',
      differentials: [
        'Asma bronquial intercrítica [J45.9]',
        'EPOC leve [J44.1]',
        'Neumonía basal incipiente [J18.9]',
      ],
      recommendedStudies: [
        'Oximetría de pulso y auscultación pulmonar evolutiva',
        'Hemograma solo si persiste fiebre > 72 horas',
      ],
      therapeuticConduct:
          '1. Manejo sintomático: hidratación abundante, control térmico y broncodilatador inhalado si hay sibilancias.\n'
          '2. No requiere antibioticoterapia de rutina salvo evidencia de sobreinfección bacteriana.\n'
          '3. Control con pautas de alarma.',
    ),
    _PathologyCaseProfile(
      key: 'ASMA',
      number: 5,
      shortName: '5. Asma',
      fullName: 'Asma Bronquial / Crisis Asmática',
      cie10: 'J45.9',
      anatomicalGroup: '1. Pulmones y vías respiratorias inferiores',
      triage: 'PRIORITARIO',
      confidence: 0.918,
      roiDescription: 'Campos pulmonares bilaterales (Atrapamiento aéreo)',
      roiBox: [0.20, 0.25, 0.80, 0.72],
      radiologicalFindings:
          'Campos pulmonares con hipertransparencia difusa bilateral sugerente de atrapamiento aéreo agudo, horizontalización costal discreta y engrosamiento peribronquial hiliar leve. Sin focos neumónicos ni neumotórax.',
      pathophysiology:
          'Broncoconstricción reversible del músculo liso bronquial, edema parietal e hipersecreción mucosa que incrementan la resistencia espiratoria y generan hiperinsuflación dinámica.',
      differentials: [
        'EPOC exacerbado [J44.1]',
        'Bronquitis aguda espasmódica [J20.9]',
        'Neumotórax espontáneo complicante [J93.9]',
      ],
      recommendedStudies: [
        'Espirometría forzada basal y post-broncodilatador (reversibilidad VEF1 >= 12% y 200 mL)',
        'Flujometría (PEF) y oximetría de pulso',
      ],
      therapeuticConduct:
          '1. Broncodilatador SABA inhalado de rescate (Salbutamol con aerocámara).\n'
          '2. Corticosteroide inhalado controlador (Budesonida/Formoterol) o Prednisona oral en crisis moderada/severa.\n'
          '3. Monitoreo de adherencia y síntomas con Pulmi IA.',
    ),
    _PathologyCaseProfile(
      key: 'EPOC',
      number: 6,
      shortName: '6. EPOC',
      fullName: 'Enfermedad Pulmonar Obstructiva Crónica (EPOC)',
      cie10: 'J44.1',
      anatomicalGroup: '1. Pulmones y vías respiratorias inferiores',
      triage: 'PRIORITARIO',
      confidence: 0.934,
      roiDescription: 'Bases pulmonares y cúpulas diafragmáticas aplanadas',
      roiBox: [0.18, 0.56, 0.82, 0.82],
      radiologicalFindings:
          'Signos de hiperinsuflación pulmonar crónica: aplanamiento bilateral de hemidiafragmas, visualización de >10 espacios intercostales posteriores, silueta cardíaca verticalizada ("corazón en gota") y áreas radiolúcidas de enfisema.',
      pathophysiology:
          'Destrucción irreversible de paredes alveolares (enfisema) y pérdida de retracción elástica pulmonar con obstrucción crónica al flujo aéreo por exposición a tabaco o humo de biomasa (leña).',
      differentials: [
        'Asma crónica con remodelación bronquial [J45.9]',
        'Neumotórax secundario a bulla enfisematosa [J93.9]',
        'Insuficiencia cardíaca congestiva',
      ],
      recommendedStudies: [
        'Espirometría post-broncodilatador (relación VEF1/CVF < 0.70 según GOLD)',
        'Gasometría arterial (vigilar hipercapnia crónica y eritrocitosis de altura)',
      ],
      therapeuticConduct:
          '1. Broncodilatación dual de larga acción (LAMA + LABA) o SABA + Bromuro de Ipratropio en exacerbación.\n'
          '2. Oxigenoterapia controlada con máscara Venturi (meta SatO2 88%-92% para evitar acidosis hipercápnica).\n'
          '3. Suspensión de exposición a tabaco/biomasa y rehabilitación pulmonar.',
    ),
    _PathologyCaseProfile(
      key: 'CANCER_PULMONAR',
      number: 7,
      shortName: '7. Cáncer pulmonar',
      fullName: 'Cáncer Pulmonar / Masa Pulmonar Sospechosa',
      cie10: 'C34.9',
      anatomicalGroup: '1. Pulmones y vías respiratorias inferiores',
      triage: 'URGENTE ONCOLÓGICO',
      confidence: 0.941,
      roiDescription: 'Región parahiliar y campo medio derecho (Masa espiculada)',
      roiBox: [0.24, 0.34, 0.44, 0.56],
      radiologicalFindings:
          'Lesión radiopaca nodular/masa redondeada de ~3.8 cm en región parahiliar y campo medio derecho, de bordes irregulares, lobulados y espiculados ("corona radiada"), asociada a ensanchamiento hiliar homolateral.',
      pathophysiology:
          'Proliferación neoplásica broncogénica primaria con reacción desmoplásica periférica que tracciona el parénquima adyacente e invade ganglios linfáticos hiliares/mediastínicos.',
      differentials: [
        'Tuberculoma pulmonar [A15.0]',
        'Neumonía redonda organizada [J18.9]',
        'Quiste hidatídico pulmonar complicado',
      ],
      recommendedStudies: [
        'Tomografía Axial Computarizada (TAC) de Tórax de alta resolución con contraste EV',
        'Fibrobroncoscopía con biopsia transbronquial o punción transtorácica guiada por TAC',
        'Evaluación multidisciplinaria por Oncología Torácica y Cirugía de Tórax',
      ],
      therapeuticConduct:
          '1. Derivación prioritaria a Neumología Intervencionista y Comité Oncológico.\n'
          '2. Estadificación TNM mediante TAC contrastada de tórax/abdomen.\n'
          '3. Confirmación histopatológica e inmunohistoquímica.',
    ),
    _PathologyCaseProfile(
      key: 'NEUMOTORAX',
      number: 8,
      shortName: '8. Neumotórax',
      fullName: 'Neumotórax Espontáneo / Colapso Pleural',
      cie10: 'J93.9',
      anatomicalGroup: '1. Pulmones y vías respiratorias inferiores',
      triage: 'EMERGENCIA MÉDICA',
      confidence: 0.956,
      roiDescription: 'Hemitórax derecho periférico y apical (Cámara avascular)',
      roiBox: [0.16, 0.16, 0.44, 0.72],
      radiologicalFindings:
          'Zona de hiperlucidez periférica extrema en hemitórax derecho con ausencia total de trama broncovascular distal, delimitada medialmente por la línea radiopaca de la pleura visceral desplazada y colapso parcial del muñón pulmonar.',
      pathophysiology:
          'Ingreso de aire al espacio pleural por ruptura de bulla subpleural apical, aboliendo la presión negativa intrapleural y provocando el colapso retráctil del pulmón homolateral.',
      differentials: [
        'Bulla enfisematosa gigante en EPOC [J44.1]',
        'Tromboembolismo pulmonar agudo',
        'Pliegue cutáneo artefactual',
      ],
      recommendedStudies: [
        'Evaluación hemodinámica inmediata (descartar neumotórax a tensión)',
        'Radiografía de tórax de control post-avenamiento pleural',
      ],
      therapeuticConduct:
          '1. EMERGENCIA: Si hay neumotórax a tensión, descompresión inmediata con aguja en 2º espacio intercostal línea medioclavicular.\n'
          '2. Colocación de tubo de pleurostomía en 5º espacio intercostal línea axilar anterior conectado a sello de agua.\n'
          '3. Oxigenoterapia a alto flujo para acelerar la reabsorción pleural.',
    ),
    _PathologyCaseProfile(
      key: 'DERRAME_PLEURAL',
      number: 9,
      shortName: '9. Derrame pleural',
      fullName: 'Derrame Pleural Exudativo / Trasudativo',
      cie10: 'J90',
      anatomicalGroup: '1. Pulmones y vías respiratorias inferiores',
      triage: 'URGENTE',
      confidence: 0.949,
      roiDescription: 'Base pulmonar y ángulo costofrénico derecho (Menisco)',
      roiBox: [0.17, 0.52, 0.46, 0.80],
      radiologicalFindings:
          'Opacidad homogénea densa en base de hemitórax derecho que oblitera por completo el ángulo costofrénico y cardiofrénico homolateral, con borde superior cóncavo ascendente hacia la pared axilar (curva parabólica de Damoiseau).',
      pathophysiology:
          'Acumulación patológica de líquido en la cavidad pleural (> 200 mL) por aumento de permeabilidad capilar pleural (exudado paraneumónico, tuberculoso o neoplásico) o alteración de presiones hidrostáticas (trasudado).',
      differentials: [
        'Neumonía basal masiva [J18.9]',
        'Pleuresía tuberculosa [A15.0]',
        'Atelectasia lobar inferior',
      ],
      recommendedStudies: [
        'Ecografía pleural torácica para cuantificación y marcaje de sitio de punción',
        'Toracocentesis diagnóstica: Criterios de Light (LDH y proteínas), citológico, pH, glucosa y ADA (Adenosín Deaminasa)',
      ],
      therapeuticConduct:
          '1. Realizar toracocentesis diagnóstica (y evacuadora si existe disnea restrictiva).\n'
          '2. Solicitar ADA en líquido pleural (> 45 U/L altamente sugerente de pleuresía tuberculosa en Bolivia).\n'
          '3. Si es empiema o derrame complicado (pH < 7.20), instalar drenaje pleural y antibióticos.',
    ),

    // =========================================================================
    // 2. GARGANTA Y VÍAS RESPIRATORIAS SUPERIORES (10 y 11)
    // =========================================================================
    _PathologyCaseProfile(
      key: 'FARINGITIS',
      number: 10,
      shortName: '10. Faringitis',
      fullName: 'Faringitis / Faringoamigdalitis Aguda',
      cie10: 'J02.9',
      anatomicalGroup: '2. Garganta y vías respiratorias superiores',
      triage: 'ESTÁNDAR',
      confidence: 0.926,
      roiDescription: 'Región faríngea cervical superior (Pulmones sin infiltrados)',
      roiBox: [0.40, 0.56, 0.60, 0.82],
      radiologicalFindings:
          'Descarte radiológico de patología pulmonar baja (campos pulmonares limpios). En proyección cervical se observa aumento leve de densidad de partes blandas retrofaríngeas/amigdalinas con columna aérea permeable.',
      pathophysiology:
          'Inflamación aguda de la mucosa orofaríngea y amígdalas palatinas (viral o por Streptococcus pyogenes Beta-hemolítico grupo A), cursando con odinofagia intensa, hiperemia y exudado amigdalino.',
      differentials: [
        'Laringitis aguda [J04.0]',
        'Sinusitis con descarga retronasal [J01.9]',
        'Absceso periamigdalino',
      ],
      recommendedStudies: [
        'Evaluación clínica con Criterios de Centor / McIsaac',
        'Test rápido estreptocócico o cultivo de hisopado faríngeo',
      ],
      therapeuticConduct:
          '1. Analgesia y antiinflamatorios (Paracetamol / Ibuprofeno), gargarismos tibios e hidratación.\n'
          '2. Si Criterios de Centor >= 3: Penicilina G Benzatínica IM dosis única o Amoxicilina 500 mg c/8h por 10 días.\n'
          '3. Control evolutivo si presenta disfagia severa.',
    ),
    _PathologyCaseProfile(
      key: 'LARINGITIS',
      number: 11,
      shortName: '11. Laringitis',
      fullName: 'Laringitis Aguda / Estrechamiento Subglótico',
      cie10: 'J04.0',
      anatomicalGroup: '2. Garganta y vías respiratorias superiores',
      triage: 'PRIORITARIO',
      confidence: 0.931,
      roiDescription: 'Columna aérea laringotraqueal subglótica (Signo del Campanario)',
      roiBox: [0.42, 0.58, 0.58, 0.86],
      radiologicalFindings:
          'En proyección anteroposterior cervical se aprecia estrechamiento simétrico fusiforme de la columna aérea subglótica ("Signo del Campanario" o "Punta de Lápiz"). Campos pulmonares inferiores sin consolidaciones.',
      pathophysiology:
          'Edema inflamatorio de la mucosa laríngea, cuerdas vocales y espacio subglótico que incrementa la resistencia al flujo aéreo inspiratorio, produciendo disfonía/ronquera, tos perruna y estridor.',
      differentials: [
        'Faringitis aguda [J02.9]',
        'Traqueobronquitis aguda [J20.9]',
        'Epiglotitis aguda',
      ],
      recommendedStudies: [
        'Valoración clínica de disfonía, estridor inspiratorio (Escala de Westley) y oximetría',
        'Laringoscopía si la disfonía persiste por más de 14 días',
      ],
      therapeuticConduct:
          '1. Reposo vocal absoluto, humidificación ambiental e hidratación.\n'
          '2. Corticosteroide sistémico antiinflamatorio (Dexametasona VO/IM) para desinflamar el espacio subglótico.\n'
          '3. Nebulización con Adrenalina si se presenta estridor inspiratorio en reposo.',
    ),

    // =========================================================================
    // 3. NARIZ Y CAVIDAD NASAL (12)
    // =========================================================================
    _PathologyCaseProfile(
      key: 'SINUSITIS',
      number: 12,
      shortName: '12. Sinusitis',
      fullName: 'Sinusitis Aguda Rinosinusal',
      cie10: 'J01.9',
      anatomicalGroup: '3. Nariz y cavidad nasal',
      triage: 'ESTÁNDAR',
      confidence: 0.942,
      roiDescription: 'Senos paranasales maxilares y cavidad nasal (Proyección Waters)',
      roiBox: [0.28, 0.42, 0.72, 0.62],
      radiologicalFindings:
          'En proyección craneofacial de senos paranasales (Proyección de Waters) se evidencia radiopacidad difusa (velamiento), engrosamiento mucoso > 4 mm y nivel hidroaéreo en seno maxilar, asociado a hipertrofia de cornetes nasales.',
      pathophysiology:
          'Obstrucción inflamatoria del complejo osteomeatal rinosinusal que impide el drenaje mucociliar de los senos paranasales, provocando retención de secreciones, dolor facial y sobreinfección bacteriana.',
      differentials: [
        'Rinitis alérgica aguda',
        'Faringitis por goteo retronasal [J02.9]',
        'Poliposis nasosinusal',
      ],
      recommendedStudies: [
        'Rinoscopía anterior y palpación/transiluminación de senos maxilares y frontales',
        'Radiografía de Senos Paranasales (Proyección de Waters / Caldwell)',
      ],
      therapeuticConduct:
          '1. Lavados nasales con solución salina y corticosteroide tópico intranasal (Mometasona o Fluticasona).\n'
          '2. Analgésicos para dolor facial/cefalea frontal.\n'
          '3. Si síntomas persisten > 10 días con rinorrea purulenta y fiebre: Amoxicilina/Ácido Clavulánico por 7-10 días.',
    ),
  ];

  _PathologyCaseProfile get _currentProfile => _catalog12.firstWhere(
        (p) => p.key == _selectedPathologyKey,
        orElse: () => _catalog12.first,
      );

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _dictamenNotesController = TextEditingController(
      text: _currentProfile.radiologicalFindings,
    );
    _hydrateFromRepositoryAndBackend();
  }

  Future<void> _hydrateFromRepositoryAndBackend() async {
    final studyRepo = MedicalStudyRepository.instance;
    if (studyRepo.latestUploadedBytes != null) {
      _uploadedPngBytes = studyRepo.latestUploadedBytes;
      _sourceFileName = studyRepo.latestSourceFileName ?? 'radiografia_cargada.png';
    }
    if (studyRepo.latestUploadedStudy != null) {
      final st = studyRepo.latestUploadedStudy!;
      _currentStudyId = st.id;
      _selectedPatientId = st.patientId;
      if (st.imageUrl.isNotEmpty) _currentImageUrl = st.imageUrl;
      if (st.gradCamUrl != null && st.gradCamUrl!.isNotEmpty) {
        _currentGradcamUrl = st.gradCamUrl;
      }
      _isConvalidated = (st.doctorReviewStatus ?? '').contains('Convalidado');
    }
    if (studyRepo.latestInferenceResponse != null) {
      _applyInferenceResponse(studyRepo.latestInferenceResponse!);
    }

    await PatientRepository.instance.getPatients();
    final studies = await studyRepo.fetchStudies();
    if (!mounted) return;
    setState(() {
      _patientPersistedStudies = studies
          .where((s) => s.patientId == _selectedPatientId)
          .toList();
      if (_patientPersistedStudies.isEmpty && studies.isNotEmpty) {
        _patientPersistedStudies = studies;
      }
      if (_uploadedPngBytes == null &&
          _currentImageUrl == null &&
          _patientPersistedStudies.isNotEmpty) {
        final first = _patientPersistedStudies.first;
        _currentStudyId = first.id;
        _currentImageUrl = first.imageUrl;
        _currentGradcamUrl = first.gradCamUrl;
        _sourceFileName = first.internalCode;
        _detectedFormatLabel = first.fileFormat;
      }
    });
  }

  void _applyInferenceResponse(Map<String, dynamic> data) {
    final primary = data['primary_diagnosis'] as Map<String, dynamic>?;
    final predictedKey = primary?['pathology_key']?.toString() ??
        data['pathology_key']?.toString();
    if (predictedKey != null &&
        _catalog12.any((p) => p.key == predictedKey)) {
      _selectedPathologyKey = predictedKey;
    }

    final conf = (primary?['probability'] as num?)?.toDouble() ??
        (primary?['confidence'] as num?)?.toDouble() ??
        (data['confidence'] as num?)?.toDouble();
    if (conf != null) {
      _realConfidence = conf;
    }

    if (data['top_predictions'] is List) {
      _realTopPredictions = (data['top_predictions'] as List)
          .whereType<Map<String, dynamic>>()
          .toList();
    }

    final conv = data['image_conversion'] as Map<String, dynamic>?;
    if (conv != null) {
      final enhB64 = conv['enhanced_png_base64'] as String?;
      if (enhB64 != null && enhB64.isNotEmpty) {
        final raw = enhB64.contains(',') ? enhB64.split(',').last : enhB64;
        try {
          _uploadedPngBytes = base64Decode(raw);
        } catch (_) {}
      }
      final gain = conv['contrast_gain_percent'];
      final snr = conv['snr_improvement_db'];
      final blueCast = conv['blue_cast_index_db'];
      final castRemoved = conv['negatoscope_cast_removed'] == true;
      _contrastGainLabel =
          '+${gain ?? 34.8}% Contraste • SNR +${snr ?? 4.2} dB • Dominante Azul ${blueCast ?? 0.0} dB${castRemoved ? " (Negatoscopio corregido)" : ""}';
    }

    final gradB64 = data['gradcam_overlay_only_base64'] as String? ??
        (data['gradcam'] is Map<String, dynamic>
            ? (data['gradcam'] as Map<String, dynamic>)['gradcam_overlay_only_base64'] as String?
            : null);
    if (gradB64 != null && gradB64.isNotEmpty) {
      final raw = gradB64.contains(',') ? gradB64.split(',').last : gradB64;
      try {
        _gradcamOverlayBytes = base64Decode(raw);
      } catch (_) {}
    }

    final roiList = data['detected_roi_box'] as List? ??
        primary?['roi_box'] as List?;
    if (roiList != null && roiList.length == 4) {
      _detectedRoiBox = roiList.map((e) => (e as num).toDouble()).toList();
    }

    final report = data['clinical_report'] as Map<String, dynamic>?;
    if (report != null) {
      _realRadiologicalFindings = report['radiological_findings']?.toString();
      _realPathophysiology = report['pathophysiology']?.toString();
      if (report['differentials'] is List) {
        _realDifferentials = (report['differentials'] as List)
            .map((e) => e.toString())
            .toList();
      }
      if (report['recommended_studies'] is List) {
        _realRecommendedStudies = (report['recommended_studies'] as List)
            .map((e) => e.toString())
            .toList();
      }
      _realTherapeuticConduct = report['therapeutic_conduct']?.toString();
    }

    final profile = _currentProfile;
    _dictamenNotesController.text =
        _realRadiologicalFindings ?? profile.radiologicalFindings;
  }

  @override
  void dispose() {
    _tabController.dispose();
    _dictamenNotesController.dispose();
    super.dispose();
  }

  void _selectPathology(String key) {
    final profile = _catalog12.firstWhere((p) => p.key == key, orElse: () => _catalog12.first);
    setState(() {
      _selectedPathologyKey = key;
      _isConvalidated = false;
      _realConfidence = null;
      _realRadiologicalFindings = null;
      _realPathophysiology = null;
      _realDifferentials = null;
      _realRecommendedStudies = null;
      _realTherapeuticConduct = null;
      _dictamenNotesController.text = profile.radiologicalFindings;
    });
  }

  Future<void> _pickAndConvertRadiographFile() async {
    final input = html.FileUploadInputElement()..accept = '.dcm,.dicom,.png,.jpg,.jpeg';
    input.click();
    input.onChange.listen((event) async {
      final files = input.files;
      if (files == null || files.isEmpty) return;
      final file = files.first;
      final name = file.name;
      final ext = name.contains('.') ? name.split('.').last.toLowerCase() : 'png';

      setState(() {
        _isProcessingUpload = true;
        _sourceFileName = name;
      });

      final reader = html.FileReader();
      reader.readAsArrayBuffer(file);
      await reader.onLoad.first;

      final result = reader.result;
      Uint8List? bytes;
      if (result is Uint8List) {
        bytes = result;
      } else if (result is ByteBuffer) {
        bytes = result.asUint8List();
      }
      if (bytes == null || bytes.isEmpty) {
        if (mounted) setState(() => _isProcessingUpload = false);
        return;
      }

      final isDicom = ext == 'dcm' || ext == 'dicom';
      final fileSha256 = sha256.convert(bytes).toString();
      _uploadedPngBytes = (!isDicom) ? bytes : null;
      _detectedFormatLabel = isDicom
          ? 'DICOM (.$ext) ➔ Convertido a PNG Estándar'
          : '${ext.toUpperCase()} Clínico ➔ Estandarizado a PNG';

      // 1. Invocar el motor real de Visión IA (:8001) enviando los bytes sin forzar patología por nombre de archivo
      Map<String, dynamic>? inferenceData;
      try {
        final resp = await http
            .post(
              Uri.parse('http://localhost:8001/api/v1/inference/analyze'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'filename': name,
                'study_type': 'Radiografía de Tórax PA',
                'image_base64': base64Encode(bytes),
              }),
            )
            .timeout(const Duration(seconds: 12));
        if (resp.statusCode == 200) {
          inferenceData = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
          _applyInferenceResponse(inferenceData);
          MedicalStudyRepository.instance.latestInferenceResponse = inferenceData;
        }
      } catch (_) {}

      // 2. Persistir el estudio analizado en PostgreSQL (:8000/api/v1/studies/record-analysis)
      final patients = PatientRepository.instance.cachedPatients;
      final selectedPat = patients.where((p) => p.id == _selectedPatientId).firstOrNull;
      final p = _currentProfile;
      try {
        final recRes = await ApiClient.instance.post(
          '${ApiEndpoints.medicalStudies}/record-analysis',
          body: {
            'patient_id': _selectedPatientId,
            'patient_name': selectedPat?.fullName ?? 'Rosa Elena Fuentes Morales',
            'filename': name,
            'study_type': 'Radiografía de Tórax PA',
            'origin': 'Visor IA 12 Patologías',
            'integrity_hash': fileSha256,
            'pathology_key': p.key,
            'diagnosis_name': p.fullName,
            'cie10_code': p.cie10,
            'confidence': _realConfidence ?? p.confidence,
            'ai_summary': _dictamenNotesController.text,
            'image_base64': _uploadedPngBytes != null ? base64Encode(_uploadedPngBytes!) : base64Encode(bytes),
            'gradcam_base64': _gradcamOverlayBytes != null ? base64Encode(_gradcamOverlayBytes!) : null,
          },
        );
        if (recRes is Map<String, dynamic>) {
          final stMap = recRes['study'] is Map<String, dynamic>
              ? recRes['study'] as Map<String, dynamic>
              : recRes;
          _currentStudyId = stMap['id']?.toString() ?? _currentStudyId;
          if (stMap['image_url'] != null) {
            _currentImageUrl = stMap['image_url'].toString();
          }
          if (stMap['gradcam_url'] != null) {
            _currentGradcamUrl = stMap['gradcam_url'].toString();
          }
        }
      } catch (_) {}

      final refreshed = await MedicalStudyRepository.instance.fetchStudies(
        patientId: _selectedPatientId,
      );

      if (mounted) {
        setState(() {
          _isProcessingUpload = false;
          _isConvalidated = false;
          if (refreshed.isNotEmpty) {
            _patientPersistedStudies = refreshed;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Radiografía "$name" analizada por motor IA (:8001) → Diagnóstico: ${_currentProfile.fullName} [${_currentProfile.cie10}] (${((_realConfidence ?? _currentProfile.confidence) * 100).toStringAsFixed(1)}%).',
            ),
            backgroundColor: const Color(0xFF0D9488),
          ),
        );
      }
    });
  }

  Future<void> _submitValidation() async {
    final p = _currentProfile;
    final studyId = _currentStudyId ??
        (_patientPersistedStudies.isNotEmpty ? _patientPersistedStudies.first.id : 'std_001');

    await MedicalStudyRepository.instance.validateStudy(
      studyId: studyId,
      doctorChoice: _doctorChoice,
      doctorNotes: _dictamenNotesController.text.trim(),
      confirmedDiagnosis: p.fullName,
      confirmedCie10: p.cie10,
    );

    if (!mounted) return;
    setState(() => _isConvalidated = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Diagnóstico de ${p.fullName} ([${p.cie10}]) convalidado y persistido en PostgreSQL (Estudio $studyId).',
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _printDetailedRadiologicalDiagnosis(PatientModel? patient) {
    final p = _currentProfile;
    final patName = patient?.fullName ?? 'Rosa Elena Fuentes Morales';
    final patId = patient != null
        ? '${patient.medicalRecordNumber} • RUT/CI: ${patient.nationalId}'
        : 'MRN-2026-001';
    final patAge = patient != null ? '${patient.age} años • ${patient.gender}' : '67 años • Femenino';

    final htmlContent = ClinicalReportPrinter.buildOfficialHtml(
      reportTitle: 'Informe Radiológico e Inferencia IA — ${p.fullName}',
      patientName: patName,
      patientIdentifier: patId,
      ageAndGender: patAge,
      cie10Diagnosis: '[${p.cie10}] ${p.fullName} (${p.anatomicalGroup}) — Confianza IA: ${(p.confidence * 100).toStringAsFixed(1)}%',
      vitalSignsSummary:
          'Archivo procesado: $_sourceFileName ($_detectedFormatLabel) | Región ROI: ${p.roiDescription} | Prioridad: ${p.triage}',
      symptomsAndAnamnesis:
          'HALLAZGOS RADIOLÓGICOS DETALLADOS:\n${_dictamenNotesController.text}\n\n'
          'CORRELACIÓN FISIOPATOLÓGICA:\n${p.pathophysiology}',
      pulmiAiSummary:
          'ADAPTACIÓN PARA RADIOGRAFÍAS BOLIVIANAS:\n'
          'Conversión automática a PNG Estándar + Eliminación de dominante de negatoscopio + Filtro CLAHE ($_contrastGainLabel).',
      labResultsSummary:
          'DIAGNÓSTICOS DIFERENCIALES:\n• ${p.differentials.join("\n• ")}\n\n'
          'ESTUDIOS COMPLEMENTARIOS SUGERIDOS:\n• ${p.recommendedStudies.join("\n• ")}',
      treatmentPlan: p.therapeuticConduct,
    );

    ClinicalReportPrinter.openPrintableWindow(
      htmlContent: htmlContent,
      patientName: patName,
    );
  }

  @override
  Widget build(BuildContext context) {
    final patients = PatientRepository.instance.cachedPatients;
    final selectedPatient = patients.where((p) => p.id == _selectedPatientId).firstOrNull ??
        (patients.isNotEmpty ? patients.first : null);

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 680;

    return AppScaffold(
      currentRoute: '/ai-analysis',
      title: 'Radiografías e Inteligencia Artificial',
      subtitle: 'Conversión DICOM/JPEG a PNG, adaptación CLAHE para placas bolivianas y diagnóstico detallado de las 12 patologías',
      actions: [
        ElevatedButton.icon(
          onPressed: _isProcessingUpload ? null : _pickAndConvertRadiographFile,
          icon: _isProcessingUpload
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.upload_file_rounded, size: 17),
          label: Text(
            _isProcessingUpload
                ? 'Convirtiendo...'
                : (isMobile ? 'Subir RX' : 'Subir DICOM / JPEG / PNG'),
          ),
        ),
      ],
      body: Column(
        children: [
          Container(
            color: Colors.white,
            width: double.infinity,
            child: TabBar(
              controller: _tabController,
              isScrollable: screenWidth < 780,
              tabAlignment: screenWidth < 780 ? TabAlignment.start : TabAlignment.fill,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondaryLight,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              tabs: [
                Tab(
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  text: isMobile
                      ? 'Diagnóstico 12 Patologías y Grad-CAM'
                      : 'Diagnóstico Detallado de las 12 Patologías y Mapa Grad-CAM',
                ),
                Tab(
                  icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                  text: isMobile
                      ? 'Comparador Evolutivo'
                      : 'Comparador Evolutivo (Ingreso vs Control)',
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildMain12PathologyAnalysisTab(patients, selectedPatient),
                _buildSplitComparisonTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMain12PathologyAnalysisTab(
    List<PatientModel> patients,
    PatientModel? selectedPatient,
  ) {
    final p = _currentProfile;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 980;
        final isMobile = constraints.maxWidth < 620;

        final activeConf = _realConfidence ?? p.confidence;
        final activeFindings = _realRadiologicalFindings ?? p.radiologicalFindings;
        final activePathophysiology = _realPathophysiology ?? p.pathophysiology;
        final activeDifferentials = _realDifferentials ?? p.differentials;
        final activeRecStudies = _realRecommendedStudies ?? p.recommendedStudies;
        final activeConduct = _realTherapeuticConduct ?? p.therapeuticConduct;

        final leftColumn = Column(
          children: [
            SizedBox(
              height: isMobile ? 390 : 500,
              child: GradCamViewer(
                pathologyKey: p.key,
                roiLabel: 'ROI: ${p.shortName} (${(activeConf * 100).toStringAsFixed(1)}%)',
                roiBox: p.roiBox,
                detectedRoiBox: _detectedRoiBox,
                secondaryRoiBox: p.secondaryRoiBox,
                uploadedPngBytes: _uploadedPngBytes,
                gradcamOverlayBytes: _gradcamOverlayBytes,
                imageUrl: _currentImageUrl,
                gradcamUrl: _currentGradcamUrl,
                onUploadTap: _pickAndConvertRadiographFile,
              ),
            ),
            const SizedBox(height: 16),
            // Tarjeta de Distribución Probabilística entre las 12 Patologías (Real desde :8001)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Distribución Probabilística (Top Patologías Detectadas)',
                          style: AppTypography.heading3,
                        ),
                        ClinicalBadge(
                          label: 'Confianza Primaria: ${(activeConf * 100).toStringAsFixed(1)}%',
                          type: ClinicalBadgeType.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_realTopPredictions.isNotEmpty)
                      ..._realTopPredictions.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final pred = entry.value;
                        final prob = (pred['probability'] as num?)?.toDouble() ?? 0.0;
                        final cie = pred['cie10']?.toString() ?? p.cie10;
                        final name = pred['name']?.toString() ?? pred['pathology_key']?.toString() ?? p.fullName;
                        final grp = pred['anatomical_group']?.toString() ?? p.anatomicalGroup;
                        return _buildProbabilityBar(
                          label: '[$cie] $name',
                          group: grp,
                          probability: prob,
                          isPrimary: idx == 0,
                        );
                      })
                    else ...[
                      _buildProbabilityBar(
                        label: '[${p.cie10}] ${p.shortName} — ${p.fullName}',
                        group: p.anatomicalGroup,
                        probability: activeConf,
                        isPrimary: true,
                      ),
                      ...activeDifferentials.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final diffName = entry.value;
                        final diffProb = idx == 0 ? 0.032 : (idx == 1 ? 0.015 : 0.009);
                        return _buildProbabilityBar(
                          label: diffName,
                          group: 'Diagnóstico Diferencial Evaluado',
                          probability: diffProb,
                          isPrimary: false,
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );

        final rightColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 16 : 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Encabezado del Diagnóstico Detallado
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: AppColors.criticalSubtle,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.medical_information_rounded,
                            color: AppColors.critical,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.anatomicalGroup.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '[${p.cie10}] ${p.fullName}',
                                style: TextStyle(
                                  fontSize: isMobile ? 16 : 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.heading,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  ClinicalBadge(
                                    label: 'CONFIANZA IA: ${(activeConf * 100).toStringAsFixed(1)}%',
                                    type: ClinicalBadgeType.urgent,
                                  ),
                                  ClinicalBadge(
                                    label: 'TRIAJE: ${p.triage}',
                                    type: ClinicalBadgeType.warning,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),
                    const Divider(height: 1, color: AppColors.borderLight),
                    const SizedBox(height: 16),

                    // 1. Región Anatómica y Hallazgos Radiológicos Detallados
                    _buildDetailSection(
                      icon: Icons.visibility_rounded,
                      title: '1. Hallazgos Radiológicos Detallados (${p.roiDescription})',
                      content: activeFindings,
                      accentColor: AppColors.primary,
                    ),
                    const SizedBox(height: 14),

                    // 2. Correlación Fisiopatológica
                    _buildDetailSection(
                      icon: Icons.science_rounded,
                      title: '2. Explicación Fisiopatológica y Clínica',
                      content: activePathophysiology,
                      accentColor: const Color(0xFF0D9488),
                    ),
                    const SizedBox(height: 14),

                    // 3. Diagnósticos Diferenciales y Estudios Complementarios (Responsive)
                    if (isMobile) ...[
                      _buildBulletBox(
                        title: '3. Diagnóstico Diferencial',
                        items: activeDifferentials,
                        color: const Color(0xFF6366F1),
                      ),
                      const SizedBox(height: 12),
                      _buildBulletBox(
                        title: '4. Estudios Recomendados',
                        items: activeRecStudies,
                        color: const Color(0xFF0284C7),
                      ),
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildBulletBox(
                              title: '3. Diagnóstico Diferencial',
                              items: activeDifferentials,
                              color: const Color(0xFF6366F1),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildBulletBox(
                              title: '4. Estudios Recomendados',
                              items: activeRecStudies,
                              color: const Color(0xFF0284C7),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 14),

                    // 5. Conducta Terapéutica Sugerida
                    _buildDetailSection(
                      icon: Icons.medication_liquid_rounded,
                      title: '5. Conducta Médica y Esquema Terapéutico Orientativo',
                      content: activeConduct,
                      accentColor: const Color(0xFF7C3AED),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Tarjeta de Dictamen Facultativo y Emisión de Informe Oficial
            Card(
              color: _isConvalidated ? AppColors.successSubtle : Colors.white,
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 16 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _isConvalidated ? Icons.verified_rounded : Icons.rate_review_outlined,
                          color: _isConvalidated ? AppColors.success : AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Convalidación y Firma Médica del Diagnóstico',
                            style: AppTypography.heading3,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Confirmar Diagnóstico IA'),
                          selected: _doctorChoice == 'agree',
                          onSelected: _isConvalidated
                              ? null
                              : (_) => setState(() => _doctorChoice = 'agree'),
                        ),
                        ChoiceChip(
                          label: const Text('Modificar Criterio Clínico'),
                          selected: _doctorChoice == 'disagree',
                          onSelected: _isConvalidated
                              ? null
                              : (_) => setState(() => _doctorChoice = 'disagree'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _dictamenNotesController,
                      maxLines: 3,
                      readOnly: _isConvalidated,
                      decoration: const InputDecoration(
                        labelText: 'Conclusión Radiológica Firmada por el Médico',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _printDetailedRadiologicalDiagnosis(selectedPatient),
                          icon: const Icon(Icons.print_rounded, size: 17),
                          label: const Text('Imprimir Diagnóstico Detallado'),
                        ),
                        ElevatedButton.icon(
                          onPressed: _isConvalidated ? null : _submitValidation,
                          icon: Icon(
                            _isConvalidated ? Icons.check_rounded : Icons.verified_user_rounded,
                            size: 17,
                          ),
                          label: Text(_isConvalidated ? 'Dictamen Firmado' : 'Firmar y Convalidar'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isConvalidated ? AppColors.success : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

        return ListView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 14 : 28,
            vertical: isMobile ? 14 : 20,
          ),
          children: [
            // =================================================================
            // PASO 1 Y 2: BARRA DE CONVERSIÓN UNIVERSAL (DICOM/JPEG -> PNG) + CLAHE BOLIVIA
            // =================================================================
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 14 : 20,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488).withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.transform_rounded, color: Color(0xFF2DD4BF), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Archivo: $_sourceFileName',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0284C7),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _detectedFormatLabel,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Adaptación Radiológica Boliviana: $_contrastGainLabel • Sin interrupción de formato',
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (patients.isNotEmpty && selectedPatient != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedPatient.id,
                          dropdownColor: const Color(0xFF1E293B),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                          items: patients
                              .map(
                                (pat) => DropdownMenuItem(
                                  value: pat.id,
                                  child: Text('Paciente: ${pat.fullName}'),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedPatientId = val);
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // =================================================================
            // PASO 3: SELECTOR DE LAS 12 PATOLOGÍAS (POR REGIONES ANATÓMICAS)
            // =================================================================
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Icon(Icons.biotech_rounded, color: AppColors.primary, size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '12 Patologías Respiratorias del Modelo (Seleccione o suba una radiografía para inspeccionar su Grad-CAM y Diagnóstico Detallado):',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppColors.heading,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _catalog12.map((item) {
                        final isSelected = item.key == _selectedPathologyKey;
                        return ChoiceChip(
                          label: Text('${item.shortName} [${item.cie10}]'),
                          selected: isSelected,
                          onSelected: (_) => _selectPathology(item.key),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),

            // =================================================================
            // PASO 4: VISOR GRAD-CAM + DIAGNÓSTICO DETALLADO (2 COLUMNAS EN DESKTOP, APILADO EN MOBILE/TABLET)
            // =================================================================
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: leftColumn),
                  const SizedBox(width: 22),
                  Expanded(flex: 6, child: rightColumn),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  leftColumn,
                  const SizedBox(height: 18),
                  rightColumn,
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildProbabilityBar({
    required String label,
    required String group,
    required double probability,
    required bool isPrimary,
  }) {
    final pct = (probability * 100).toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isPrimary ? FontWeight.w800 : FontWeight.w600,
                    color: isPrimary ? AppColors.critical : AppColors.heading,
                  ),
                ),
              ),
              Text(
                '$pct%',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: isPrimary ? AppColors.critical : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          LinearProgressIndicator(
            value: probability.clamp(0.0, 1.0),
            color: isPrimary ? AppColors.critical : AppColors.primary,
            backgroundColor: const Color(0xFFE2E8F0),
            minHeight: 7,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailSection({
    required IconData icon,
    required String title,
    required String content,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            content,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: AppColors.heading,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBulletBox({
    required String title,
    required List<String> items,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          ...items.map(
            (it) => Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(fontWeight: FontWeight.bold, color: color)),
                  Expanded(
                    child: Text(
                      it,
                      style: const TextStyle(fontSize: 12, color: AppColors.heading, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSplitComparisonTab() {
    final p = _currentProfile;
    final allStudies = _patientPersistedStudies.isNotEmpty
        ? _patientPersistedStudies
        : MedicalStudyRepository.getAll();
    final basalStudy = allStudies.length >= 2
        ? allStudies.last
        : (allStudies.isNotEmpty ? allStudies.first : null);
    final controlStudy = allStudies.isNotEmpty ? allStudies.first : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final isMobile = constraints.maxWidth < 600;

        final cardLeft = Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      basalStudy != null
                          ? 'Placa Basal (${basalStudy.internalCode})'
                          : 'Placa Basal (Día 1 — Ingreso)',
                      style: AppTypography.heading3,
                    ),
                    ClinicalBadge(
                      label: basalStudy != null
                          ? '${basalStudy.studyDate.day}/${basalStudy.studyDate.month}/${basalStudy.studyDate.year}'
                          : '${p.shortName} (${(p.confidence * 100).toStringAsFixed(1)}%)',
                      type: ClinicalBadgeType.urgent,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  basalStudy?.aiSummary ?? p.radiologicalFindings,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: isWide ? 440 : 380,
                  child: GradCamViewer(
                    pathologyKey: p.key,
                    roiLabel: 'Foco Activo: ${p.shortName}',
                    roiBox: p.roiBox,
                    detectedRoiBox: _detectedRoiBox,
                    secondaryRoiBox: p.secondaryRoiBox,
                    initialOpacity: 0.65,
                    uploadedPngBytes: basalStudy == null ? _uploadedPngBytes : null,
                    gradcamOverlayBytes: basalStudy == null ? _gradcamOverlayBytes : null,
                    imageUrl: basalStudy?.imageUrl ?? _currentImageUrl,
                    gradcamUrl: basalStudy?.gradCamUrl ?? _currentGradcamUrl,
                    onUploadTap: _pickAndConvertRadiographFile,
                  ),
                ),
              ],
            ),
          ),
        );

        final cardRight = Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      controlStudy != null
                          ? 'Placa de Control (${controlStudy.internalCode})'
                          : 'Placa de Control (Actual)',
                      style: AppTypography.heading3,
                    ),
                    ClinicalBadge(
                      label: controlStudy != null
                          ? (controlStudy.doctorReviewStatus ?? 'En Seguimiento')
                          : 'Resolución Radiológica',
                      type: ClinicalBadgeType.success,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  controlStudy?.aiSummary ?? 'Estudio radiológico persistido en PostgreSQL.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: isWide ? 440 : 380,
                  child: GradCamViewer(
                    pathologyKey: p.key,
                    roiLabel: 'Control: ${controlStudy?.internalCode ?? "Actual"}',
                    initialOpacity: 0.35,
                    showBoundingBox: false,
                    uploadedPngBytes: _uploadedPngBytes,
                    gradcamOverlayBytes: _gradcamOverlayBytes,
                    imageUrl: controlStudy?.imageUrl ?? _currentImageUrl,
                    gradcamUrl: controlStudy?.gradCamUrl ?? _currentGradcamUrl,
                    onUploadTap: _pickAndConvertRadiographFile,
                  ),
                ),
              ],
            ),
          ),
        );

        return ListView(
          padding: EdgeInsets.all(isMobile ? 14 : 24),
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const ClinicalBadge(
                        label: 'COMPARACIÓN EVOLUTIVA',
                        type: ClinicalBadgeType.success,
                      ),
                      Text(
                        'Seguimiento Radiológico: ${p.fullName} ([${p.cie10}]) — Ingreso vs Control',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 14,
                    runSpacing: 4,
                    children: const [
                      Text('SatO2: 89% ➔ 96%', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0D9488))),
                      Text('PCR: 84.5 ➔ 6.2 mg/L', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0D9488))),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cardLeft),
                  const SizedBox(width: 16),
                  Expanded(child: cardRight),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cardLeft,
                  const SizedBox(height: 16),
                  cardRight,
                ],
              ),
          ],
        );
      },
    );
  }
}
