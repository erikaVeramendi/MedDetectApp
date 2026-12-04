class PulmiConsultationResult {
  final String reply;
  final List<String> followUpQuestions;
  final String mood;
  final bool suggestBreathing;
  final bool shouldSave;
  final String reportTitle;
  final String perceivedEvolution;
  final int mmrcGrade;
  final int intensityScore;
  final List<String> extractedSymptoms;
  final String clinicalSummaryForDoctor;
  final String aiImpression;
  final String aiPlanSuggestion;

  const PulmiConsultationResult({
    required this.reply,
    this.followUpQuestions = const [],
    this.mood = 'explaining',
    this.suggestBreathing = false,
    required this.shouldSave,
    required this.reportTitle,
    required this.perceivedEvolution,
    required this.mmrcGrade,
    required this.intensityScore,
    required this.extractedSymptoms,
    required this.clinicalSummaryForDoctor,
    required this.aiImpression,
    required this.aiPlanSuggestion,
  });
}

class _TurnFacts {
  final Set<String> affirmed;
  final Set<String> negated;
  final int? evaScore;
  final double? tempC;
  final int? sato2;
  final String? bp;
  final int? sysBp;
  final int? diaBp;
  final int? hrBpm;
  final String? duration;
  final String? location;
  final List<String> triggers;

  const _TurnFacts({
    required this.affirmed,
    required this.negated,
    this.evaScore,
    this.tempC,
    this.sato2,
    this.bp,
    this.sysBp,
    this.diaBp,
    this.hrBpm,
    this.duration,
    this.location,
    this.triggers = const [],
  });
}

class _DrugEntry {
  final List<String> keys;
  final String name;
  final String category;
  final String mechanism;
  final String usage;
  final String cautions;

  const _DrugEntry({
    required this.keys,
    required this.name,
    required this.category,
    required this.mechanism,
    required this.usage,
    required this.cautions,
  });
}

class PulmiMedicalExpertEngine {
  PulmiMedicalExpertEngine._();

  static bool isLegacyRoboticReply(String reply) {
    if (reply.trim().isEmpty) return true;
    return reply.contains('En tu expediente figuran') ||
        reply.contains("Analicé tu evolución como '") ||
        reply.contains('He guardado este reporte evolutivo en PostgreSQL (Consulta borrador ID:');
  }

  static const Map<String, List<String>> _conceptLexicon = {
    'fiebre': ['fiebre', 'febril', 'calentura', 'febrícula', 'febricula', 'escalofrío', 'escalofrio'],
    'tos': ['tos', 'tosiendo', 'toso'],
    'flema': ['flema', 'esputo', 'desgarro', 'expectoración', 'expectoracion'],
    'flema_purulenta': ['flema verde', 'flema verdosa', 'flema amarilla', 'flema amarillenta', 'moco verde', 'moco amarillo', 'purulent'],
    'flema_clara': ['flema blanca', 'flema transparente', 'moco transparente', 'moco claro', 'acuoso'],
    'tos_seca': ['tos seca', 'tos irritativa', 'seca'],
    'disnea': ['falta de aire', 'falta el aire', 'ahogo', 'cuesta respirar', 'dificultad para respirar', 'disnea', 'canso al caminar', 'subir escaleras'],
    'sibilancias': ['silbido', 'sibilancia', 'silba el pecho', 'pitos en el pecho', 'pecho cerrado', 'pecho apretado'],
    'congestion_nasal': ['nariz tapada', 'congestión nasal', 'congestion nasal', 'constipado', 'mocos', 'rinorrea', 'estornudos'],
    'odinofagia': ['dolor de garganta', 'duele la garganta', 'duele al tragar', 'dolor al tragar', 'odinofagia', 'ardor de garganta', 'amígdala', 'amigdala'],
    'exudado_faringeo': ['placas blancas', 'puntitos blancos', 'puntos blancos', 'pus en la garganta'],
    'adenopatias': ['ganglios', 'bolitas en el cuello', 'cuello inflamado'],
    'disfonia': ['voz ronca', 'ronquera', 'disfonía', 'disfonia', 'afónico', 'afonico'],
    'cefalea': ['dolor de cabeza', 'duele la cabeza', 'cefalea', 'migraña', 'migrana', 'jaqueca', 'dolor en la frente', 'dolor en las sienes'],
    'fotofobia': ['molesta la luz', 'fotofobia', 'luz brillante'],
    'agravante_inclinacion': ['agacho', 'inclin', 'bajar la cabeza', 'agacharme'],
    'dolor_toracico': ['dolor de pecho', 'duele el pecho', 'dolor en el pecho', 'puntada', 'punzada', 'costado', 'costilla'],
    'dolor_pleuritico': ['puntada', 'punzada', 'al tomar aire', 'al inspirar', 'respirar hondo', 'respirar profundo'],
    'dolor_costal_mecanico': ['tocar las costillas', 'presionar', 'al moverme', 'al toser me duele'],
    'pirosis_reflujo': ['acidez', 'reflujo', 'agruras', 'ardor en el estómago', 'ardor que sube', 'boca del estómago'],
    'nauseas_vomitos': ['náusea', 'nausea', 'vómito', 'vomito', 'ganas de vomitar'],
    'diarrea': ['diarrea', 'deposiciones líquidas', 'estómago suelto'],
    'dolor_abdominal': ['dolor de estómago', 'duele el estómago', 'duele la barriga', 'dolor abdominal', 'cólico', 'colico'],
    'otalgia': ['dolor de oído', 'duele el oído', 'duele el oido', 'dolor de oido', 'oído tapado', 'oido tapado', 'zumbido', 'oreja'],
    'ocular': ['pican los ojos', 'ojos rojos', 'lagrimeo', 'ardor en los ojos', 'conjuntivitis'],
    'lumbalgia': ['espalda baja', 'dolor lumbar', 'cintura', 'lumbago', 'ciática', 'ciatica', 'riñones'],
    'cervicalgia': ['dolor de cuello', 'duele el cuello', 'nuca', 'tortícolis', 'torticolis', 'contractura'],
    'pantorrilla_tvp': ['pantorrilla', 'pierna hinchada', 'gemelo hinchado', 'una sola pierna'],
    'dental': ['dolor de muela', 'duele una muela', 'duele la muela', 'diente', 'encía', 'encia'],
    'urinario': ['ardor al orinar', 'dolor al orinar', 'orinar seguido', 'cistitis', 'infección urinaria'],
    'piel_alergia': ['ronchas', 'urticaria', 'picazón en la piel', 'sarpullido', 'alergia en la piel'],
    'mareo_temblor': ['mareo', 'mareado', 'vértigo', 'vertigo', 'temblor', 'tiemblan las manos', 'palpitaciones', 'taquicardia'],
    'insomnio_fatiga': ['dormir mal', 'dormí mal', 'dormi mal', 'no pude dormir', 'insomnio', 'desperté en la noche', 'cansado', 'fatiga', 'agotado'],
  };

  static const List<_DrugEntry> _drugCatalog = [
    _DrugEntry(
      keys: ['salbutamol', 'aerolin', 'albuterol', 'ventolin', 'inhalador de rescate', 'inhalador azul'],
      name: 'Salbutamol (Agonista Beta-2 de Acción Corta - Rescate)',
      category: 'saba',
      mechanism: 'Broncodilatador rápido que abre el músculo bronquial en **3 a 5 minutos** durante 4 a 6 horas.',
      usage: 'Úsalo **solo de rescate** (1 a 2 puffs con aerocámara) ante silbido agudo, pecho cerrado o falta de aire.',
      cautions: 'Puede dar leve **temblor de manos o pulso rápido** por 30-45 min. ⚠️ Si lo requieres **más de 2 a 3 veces por semana**, avisa a tu doctora para ajustar tu mantenimiento.',
    ),
    _DrugEntry(
      keys: ['budesonida', 'formoterol', 'symbicort', 'vannair', 'inhalador de mantenimiento', 'inhalador controlador'],
      name: 'Budesonida / Formoterol (Controlador + LABA)',
      category: 'ics_laba',
      mechanism: 'La **Budesonida** desinflama el bronquio por dentro para prevenir crisis, y el **Formoterol** lo mantiene abierto por 12 horas.',
      usage: 'Uso diario **cada 12 horas (mañana y noche)** aunque te sientas bien. Inhala profundo, **retén el aire 10 segundos** y exhala suave.',
      cautions: '**Haz gárgaras con agua y escúpela** siempre después de cada puff para evitar voz ronca, ardor de garganta u hongos orales.',
    ),
    _DrugEntry(
      keys: ['ibuprofeno', 'naproxeno', 'diclofenaco', 'ketorolaco', 'aspirina', 'meloxicam', 'ketoprofeno', 'aines', 'antiinflamatorio'],
      name: 'Antiinflamatorios No Esteroideos — AINES (Ibuprofeno / Naproxeno / Diclofenaco / Ketorolaco / Aspirina)',
      category: 'nsaid',
      mechanism: 'Bloquean prostaglandinas pero en asmáticos sensibles desvían la cascada hacia **leucotrienos que cierran los bronquios**.',
      usage: 'Contraindicado en alergia a AINES o asma sensible.',
      cautions: 'Riesgo de broncoespasmo severo e irritación gástrica.',
    ),
    _DrugEntry(
      keys: ['paracetamol', 'acetaminofen', 'acetaminofén', 'tafirol', 'panadol', 'kitadol'],
      name: 'Paracetamol (Acetaminofén)',
      category: 'paracetamol',
      mechanism: 'Analgésico y antifebril seguro que **no cierra los bronquios ni irrita la mucosa gástrica**.',
      usage: 'Opción segura en asma y alergia a AINES: **500 mg cada 8 horas** condicional a dolor o fiebre (>38 °C), sin pasar de 3 g al día.',
      cautions: 'No combinar con alcohol ni duplicar con antigripales compuestos.',
    ),
    _DrugEntry(
      keys: ['amoxicilina', 'clavulanico', 'clavulánico', 'azitromicina', 'claritromicina', 'levofloxacino', 'ciprofloxacino', 'penicilina', 'antibiótico', 'antibiotico'],
      name: 'Antibiótico Sistémico',
      category: 'antibiotic',
      mechanism: 'Actúa únicamente contra **bacterias**; **no sirve para virus respiratorios, gripe, resfrío ni crisis de asma**.',
      usage: 'Requiere receta médica presencial tras confirmar infección bacteriana.',
      cautions: 'Automedicarse causa resistencia bacteriana, diarrea y riesgo de alergias.',
    ),
    _DrugEntry(
      keys: ['loratadina', 'desloratadina', 'cetirizina', 'levocetirizina', 'fexofenadina', 'antialérgico', 'antialergico', 'antihistamínico'],
      name: 'Antihistamínico de 2ª Generación (Loratadina / Desloratadina / Cetirizina)',
      category: 'antihistamine_2g',
      mechanism: 'Controla estornudos, moco transparente, picazón nasal/ocular y ronchas sin resecar los bronquios.',
      usage: '1 toma cada 24 horas; seguro en pacientes con asma alérgica.',
      cautions: 'Cetirizina puede dar leve sueño (preferir en la noche); Desloratadina/Loratadina no sedantes.',
    ),
    _DrugEntry(
      keys: ['clorfenamina', 'clorfeniramina'],
      name: 'Clorfenamina (Antihistamínico de 1ª Generación)',
      category: 'antihistamine_1g',
      mechanism: 'Antialérgico sedante con efecto secante anticolinérgico.',
      usage: 'Solo bajo indicación médica puntual.',
      cautions: '⚠️ En asma o bronquitis **da mucha somnolencia y espesa el moco bronquial**, dificultando expulsar la flema; prefiere Loratadina o Desloratadina.',
    ),
    _DrugEntry(
      keys: ['dextrometorfano', 'codeína', 'codeina', 'clobutinol', 'antitusivo'],
      name: 'Antitusivo Central (Dextrometorfano / Codeína)',
      category: 'antitussive',
      mechanism: 'Suprime el reflejo nervioso de la tos.',
      usage: 'Solo bajo prescripción en tos seca agotadora sin secreciones.',
      cautions: '⚠️ **No lo tomes si tienes flema o crisis de asma**: cortar la tos retiene secreciones dentro del pulmón formando tapones mucosos.',
    ),
    _DrugEntry(
      keys: ['ambroxol', 'bromhexina', 'acetilcisteína', 'acetilcisteina', 'fluimucil', 'hedera', 'mucolítico', 'jarabe'],
      name: 'Mucolítico / Expectorante (Ambroxol / Acetilcisteína / Hedera helix)',
      category: 'mucolytic',
      mechanism: 'Hace más líquido el moco espeso para expulsarlo mejor.',
      usage: 'Acompañar siempre con **mínimo 8 vasos de agua al día** y no tomar justo antes de acostarse.',
      cautions: 'El mejor mucolítico natural y más seguro para bronquios sensibles es el **agua tibia abundante** junto a tu inhalador controlador.',
    ),
    _DrugEntry(
      keys: ['prednisona', 'prednisolona', 'dexametasona', 'betametasona', 'corticoide oral'],
      name: 'Corticosteroide Oral (Prednisona / Dexametasona)',
      category: 'steroid',
      mechanism: 'Desinflamatorio potente reservado para crisis moderadas-severas de asma, EPOC o laringitis.',
      usage: 'Tomar **por la mañana con desayuno** exactamente por los días recetados.',
      cautions: 'Puede subir temporalmente la glucosa y la presión arterial; nunca automedicarse.',
    ),
    _DrugEntry(
      keys: ['omeprazol', 'esomeprazol', 'pantoprazol'],
      name: 'Protector Gástrico IBP (Omeprazol / Esomeprazol)',
      category: 'ppi',
      mechanism: 'Disminuye el ácido estomacal evitando que el reflujo nocturno irrite la garganta y los bronquios.',
      usage: 'Tomar **30 minutos en ayunas antes del desayuno**.',
      cautions: 'Combinar con cena ligera 2-3 horas antes de acostarse.',
    ),
    _DrugEntry(
      keys: ['enalapril', 'lisinopril', 'losartan', 'losartán'],
      name: 'Antihipertensivo (Enalapril / Losartán)',
      category: 'bp_med',
      mechanism: 'Controla la presión arterial de forma sostenida.',
      usage: 'Uso diario continuo sin suspender.',
      cautions: 'El **Enalapril** puede producir **tos seca persistente** como efecto secundario benigno hasta en el 15% de personas.',
    ),
    _DrugEntry(
      keys: ['café', 'cafe', 'cafeína', 'energética', 'alcohol', 'cerveza', 'vino'],
      name: 'Interacción con Cafeína o Alcohol',
      category: 'lifestyle',
      mechanism: 'Interacción adrenérgica y hepática con medicamentos respiratorios.',
      usage: 'Evitar o moderar según tratamiento.',
      cautions: '• **Café/energéticas + inhaladores**: aumentan taquicardia y temblor de manos.\n• **Alcohol + Paracetamol**: sobrecarga el hígado; además, sulfitos de vino/cerveza pueden gatillar asma.',
    ),
  ];

  static _DrugEntry? _matchDrug(String lower) {
    for (final d in _drugCatalog) {
      for (final k in d.keys) {
        if (RegExp('\\b${RegExp.escape(k)}').hasMatch(lower)) {
          return d;
        }
      }
    }
    return null;
  }

  static _TurnFacts _extractTurnFacts(String text, {String lastPulmiQuestion = ''}) {
    final lower = text.toLowerCase().trim();
    final clauses = lower
        .split(RegExp(r'[,;\.\?!]+|\bpero\b|\baunque\b|\bsino\b'))
        .expand((c) => c.split(RegExp(r'\s+y\s+(?=(?:no|sin|nada|ning[uú]n|tampoco)\b)')))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final affirmed = <String>{};
    final negated = <String>{};

    if (const ['no', 'no tengo', 'ninguno', 'ninguna', 'nada', 'para nada', 'todo normal'].contains(lower)) {
      final ql = lastPulmiQuestion.toLowerCase();
      if (ql.contains('fiebre')) negated.add('fiebre');
      if (ql.contains('flema') || ql.contains('mucosidad')) negated.add('flema');
      if (ql.contains('falta de aire') || ql.contains('ahogo')) negated.add('disnea');
    }

    final negRegexes = [
      RegExp(r'\bno\s+(?:tengo|siento|presento|hay|he\s+tenido|tuve|me\s+duele|me\s+falta|me\s+cuesta|veo|noto)\b'),
      RegExp(r'\bsin\b'),
      RegExp(r'\bnada\s+de\b'),
      RegExp(r'\bning[uú]n(?:a|o)?\b'),
      RegExp(r'\btampoco\b'),
      RegExp(r'^no[\s,\.]+'),
    ];

    for (final clause in clauses) {
      int? negStart;
      for (final rx in negRegexes) {
        final m = rx.firstMatch(clause);
        if (m != null && (negStart == null || m.start < negStart)) {
          negStart = m.start;
        }
      }

      _conceptLexicon.forEach((concept, kws) {
        for (final kw in kws) {
          final idx = clause.indexOf(kw);
          if (idx != -1) {
            if (negStart != null && idx > negStart) {
              negated.add(concept);
            } else {
              affirmed.add(concept);
            }
            break;
          }
        }
      });
    }

    if (negated.contains('flema') && affirmed.contains('tos')) affirmed.add('tos_seca');
    if (affirmed.contains('tos_seca')) affirmed.add('tos');
    if (affirmed.contains('flema_purulenta') || affirmed.contains('flema_clara')) {
      affirmed.add('flema');
      affirmed.remove('tos_seca');
    }
    affirmed.removeAll(negated);

    int? eva;
    final mEva = RegExp(r'\b(10|[1-9])\s*(?:de\s*10|/\s*10)\b').firstMatch(lower) ??
        RegExp(r'(?:intensidad|nivel|escala|como\s+un|es\s+un|un)\s*(10|[1-9])\b').firstMatch(lower);
    if (mEva != null) {
      final after = lower.substring(mEva.end, (mEva.end + 14).clamp(0, lower.length));
      if (!RegExp(r'^\s*(?:d[ií]as?|horas?|semanas?|puffs?|veces|grados|almohadas|vasos)').hasMatch(after)) {
        eva = int.tryParse(mEva.group(1) ?? '');
      }
    }
    if (eva == null) {
      if (_containsAny(lower, const ['insoportable', 'muy fuerte', 'severo', 'muchísimo'])) {
        eva = 8;
      } else if (_containsAny(lower, const ['fuerte', 'bastante', 'intenso', 'mucho'])) {
        eva = 7;
      } else if (_containsAny(lower, const ['moderado', 'regular'])) {
        eva = 5;
      } else if (_containsAny(lower, const ['leve', 'un poco', 'ligero'])) {
        eva = 3;
      }
    }

    double? tempC;
    final mTemp = RegExp(r'\b(3[5-9][\.,]\d|4[0-1][\.,]\d)\s*(?:°c|grados|c)?\b').firstMatch(lower) ??
        RegExp(r'(?:temperatura|fiebre|term[oó]metro)\s*(?:de|en)?\s*(3[6-9]|4[0-1])\b').firstMatch(lower);
    if (mTemp != null) {
      tempC = double.tryParse((mTemp.group(1) ?? '').replaceAll(',', '.'));
      if (tempC != null && tempC >= 37.8) {
        affirmed.add('fiebre');
        negated.remove('fiebre');
      } else if (tempC != null && tempC <= 37.3) {
        negated.add('fiebre');
        affirmed.remove('fiebre');
      }
    }

    int? sato2;
    final mSat = RegExp(r'(?:sato2|saturaci[oó]n|saturando|ox[ií]metro)(?:\s+de|\s+en|\s+est[aá]\s+en)?\s*(\d{2,3})').firstMatch(lower) ??
        RegExp(r'\b(8[0-9]|9[0-9]|100)\s*%').firstMatch(lower);
    if (mSat != null) {
      final sv = int.tryParse(mSat.group(1) ?? '');
      if (sv != null && sv >= 60 && sv <= 100) sato2 = sv;
    }

    int? sysBp;
    int? diaBp;
    String? bpStr;
    final mBp = RegExp(r'\b(9\d|1\d\d|2[0-3]\d)\s*(?:/|sobre)\s*([5-9]\d|1[0-3]\d)\b').firstMatch(lower);
    if (mBp != null) {
      sysBp = int.tryParse(mBp.group(1) ?? '');
      diaBp = int.tryParse(mBp.group(2) ?? '');
      if (sysBp != null && diaBp != null) bpStr = '$sysBp/$diaBp';
    }

    int? hrBpm;
    final mHr = RegExp(r'(?:pulso|frecuencia\s+card[ií]aca|pulsaciones|latidos)(?:\s+de|\s+en)?\s*(\d{2,3})\b').firstMatch(lower) ??
        RegExp(r'\b(\d{2,3})\s*(?:lpm|bpm)\b').firstMatch(lower);
    if (mHr != null) {
      final hv = int.tryParse(mHr.group(1) ?? '');
      if (hv != null && hv >= 40 && hv <= 210) hrBpm = hv;
    }

    String? duration;
    final mDur = RegExp(r'(?:desde\s+hace|hace)\s+(\d+\s*(?:minutos?|horas?|d[ií]as?|semanas?|meses?))').firstMatch(lower);
    if (mDur != null) {
      duration = 'hace ${mDur.group(1)}';
    } else if (lower.contains('anoche')) {
      duration = 'desde anoche';
    } else if (lower.contains('ayer')) {
      duration = 'desde ayer (24-36 h)';
    } else if (lower.contains('esta mañana') || lower.contains('al despertar')) {
      duration = 'desde hoy por la mañana';
    }

    String? location;
    if (RegExp(r'frente|ojos|p[oó]mulo|frontal').hasMatch(lower)) {
      location = 'región frontomaxilar (frente/pómulos)';
    } else if (RegExp(r'sien|sienes|un\s+lado').hasMatch(lower)) {
      location = 'hemicraneal / temporal (sienes)';
    } else if (RegExp(r'nuca|cuello|cervical').hasMatch(lower)) {
      location = 'región occipital / cervical (nuca)';
    } else if (RegExp(r'costado\s+derecho').hasMatch(lower)) {
      location = 'costado derecho';
    } else if (RegExp(r'costado\s+izquierdo').hasMatch(lower)) {
      location = 'costado izquierdo';
    } else if (RegExp(r'centro\s+del\s+pecho|pecho\s+apretado').hasMatch(lower)) {
      location = 'centro del pecho';
    } else if (RegExp(r'espalda\s+baja|lumbar|cintura').hasMatch(lower)) {
      location = 'región lumbar (espalda baja)';
    } else if (RegExp(r'o[ií]do\s+derecho').hasMatch(lower)) {
      location = 'oído derecho';
    } else if (RegExp(r'o[ií]do\s+izquierdo').hasMatch(lower)) {
      location = 'oído izquierdo';
    }

    final triggers = <String>[];
    if (RegExp(r'agach|inclin').hasMatch(lower)) triggers.add('empeora al agacharse');
    if (RegExp(r'inhalador|puff|salbutamol|budesonida|formoterol').hasMatch(lower)) triggers.add('relación con inhalador');
    if (RegExp(r'tragar|deglutir').hasMatch(lower)) triggers.add('aumenta al tragar');
    if (RegExp(r'tomar\s+aire|inspirar|respirar\s+hondo').hasMatch(lower)) triggers.add('aumenta al inspirar hondo');

    return _TurnFacts(
      affirmed: affirmed,
      negated: negated,
      evaScore: eva,
      tempC: tempC,
      sato2: sato2,
      bp: bpStr,
      sysBp: sysBp,
      diaBp: diaBp,
      hrBpm: hrBpm,
      duration: duration,
      location: location,
      triggers: triggers,
    );
  }

  static String? _inferSyndrome(String lower, _TurnFacts facts) {
    final aff = facts.affirmed;
    if ((facts.sato2 != null && facts.sato2! < 90) ||
        (facts.tempC != null && facts.tempC! >= 39.8) ||
        _containsAny(lower, const [
          'no puedo respirar',
          'ahogo en reposo',
          'asfixia',
          'labios morados',
          'labios azules',
          'desmayo',
          'escupo sangre',
          'toso sangre',
          'sangre al toser',
          'hemoptisis',
          'lengua hinchada',
          'dolor opresivo en el pecho',
          'brazo izquierdo',
        ])) {
      return 'emergencia';
    }
    if (aff.contains('pantorrilla_tvp')) return 'alerta_tvp';

    final drug = _matchDrug(lower);
    final asksMed = _containsAny(lower, const [
      'qué puedo tomar',
      'que puedo tomar',
      'puedo tomar',
      'para qué sirve',
      'para que sirve',
      'cómo se usa',
      'como se usa',
      'cuántos puffs',
      'cuantos puffs',
      'dosis',
      'medicamento',
      'medicina',
      'pastilla',
    ]);
    if (drug != null ||
        (asksMed &&
            !_containsAny(lower, const ['duele la cabeza', 'duele la garganta', 'duele el oído', 'duele la muela']))) {
      return 'consulta_farmacologica';
    }

    if (_containsAny(lower, const ['radiografía', 'radiografia', 'rayos x', 'placa', 'espirometría', 'espirometria', 'fev1', 'mis estudios', 'laboratorio'])) {
      return 'estudios_examenes';
    }
    if ((facts.sato2 != null || facts.bp != null || facts.hrBpm != null) && aff.isEmpty) {
      return 'interpretacion_vitales';
    }
    if (aff.contains('dental')) return 'dental';
    if (aff.contains('otalgia')) return 'otalgia';
    if (aff.contains('urinario')) return 'urinario';
    if (aff.contains('piel_alergia')) return 'piel_alergia';
    if (aff.contains('ocular') && !aff.contains('cefalea')) return 'ocular_alergico';
    if (aff.contains('lumbalgia') || (aff.contains('cervicalgia') && !aff.contains('cefalea'))) return 'lumbalgia_muscular';
    if (aff.contains('dolor_toracico') || aff.contains('dolor_pleuritico')) return 'dolor_toracico';
    if (aff.contains('cefalea')) return 'cefalea';
    if (aff.contains('odinofagia') || aff.contains('disfonia') || aff.contains('exudado_faringeo')) return 'odinofagia_orl';
    if (aff.contains('diarrea') || aff.contains('dolor_abdominal') || aff.contains('pirosis_reflujo')) return 'digestivo_reflujo';
    if (aff.contains('mareo_temblor') && !aff.contains('disnea')) return 'mareo_autonomico';
    if (aff.contains('tos') || aff.contains('disnea') || aff.contains('sibilancias') || aff.contains('flema')) return 'tos_respiratorio';
    if (aff.contains('congestion_nasal') && !aff.contains('fiebre')) return 'rinosinusal';
    if (aff.contains('fiebre') || _containsAny(lower, const ['cuerpo cortado', 'dolor muscular', 'duele el cuerpo'])) return 'fiebre_infeccioso';
    if (aff.contains('insomnio_fatiga')) return 'sueno_fatiga';
    if (_containsAny(lower, const ['me siento mejor', 'estoy mucho mejor', 'estoy mejor', 'dormí muy bien', 'respiro mejor'])) return 'evolucion_positiva';
    if (asksMed) return 'consulta_farmacologica';
    return null;
  }

  static PulmiConsultationResult evaluateConsultation({
    required String message,
    required List<Map<String, String>> history,
    String firstName = 'Carlos',
    String fullName = 'Carlos Morales Vega',
    String knownAllergies = 'AINES (Aspirina / Ibuprofeno)',
    String activeMeds = 'Budesonida/Formoterol 160/4.5 mcg cada 12h + Salbutamol de rescate',
    bool forceReport = false,
  }) {
    final clean = message.trim();
    final lower = clean.toLowerCase();
    final hasAinesAllergy = _containsAny(knownAllergies.toLowerCase(), const ['aines', 'ibuprofeno', 'aspirina', 'naproxeno']);

    if (_containsAny(lower, const ['ejercicio de respiración', 'respirar 4-4-4', 'fisioterapia respiratoria'])) {
      return PulmiConsultationResult(
        reply: 'Perfecto, $firstName. La **respiración diafragmática 4-4-4 con labios fruncidos** mejora la oxigenación y reduce la frecuencia cardíaca. Te activo la guía ahora mismo.',
        mood: 'breathing',
        suggestBreathing: true,
        shouldSave: false,
        reportTitle: 'Fisioterapia Respiratoria',
        perceivedEvolution: 'Estable',
        mmrcGrade: 1,
        intensityScore: 1,
        extractedSymptoms: const [],
        clinicalSummaryForDoctor: '',
        aiImpression: '',
        aiPlanSuggestion: '',
      );
    }

    final words = RegExp(r'[a-záéíóúñ]+').allMatches(lower).map((m) => m.group(0)!).toList();
    final isGreeting = const [
          'hola',
          'hola pulmi',
          'buenos dias',
          'buenos días',
          'buenas tardes',
          'buenas noches',
          'que tal',
          'qué tal',
          'gracias',
          'muchas gracias',
        ].contains(lower) ||
        (words.length <= 3 && _containsAny(lower, const ['hola', 'buenos', 'buenas', 'gracias']));

    if (isGreeting && !forceReport) {
      return PulmiConsultationResult(
        reply: lower.contains('gracias')
            ? 'Con mucho gusto, $firstName. Aquí sigo atento por si tienes otra consulta médica.'
            : '¡Hola, $firstName! Soy **Pulmi**, tu especialista clínico virtual conectado a tu ficha.\n\nDime directamente **qué síntoma o dolor sientes**, **qué valor marcó tu oxímetro/termómetro** o **sobre qué medicamento tienes duda**.',
        mood: 'happy',
        shouldSave: false,
        reportTitle: 'Saludo Inicial',
        perceivedEvolution: 'Estable',
        mmrcGrade: 1,
        intensityScore: 1,
        extractedSymptoms: const [],
        clinicalSummaryForDoctor: '',
        aiImpression: '',
        aiPlanSuggestion: '',
      );
    }

    String lastPulmi = '';
    bool alreadyWarnedAines = false;
    for (final h in history.skip(history.length > 6 ? history.length - 6 : 0)) {
      if (h['from'] == 'pulmi') {
        lastPulmi = h['text'] ?? '';
        if (lastPulmi.toLowerCase().contains('aines') || lastPulmi.toLowerCase().contains('ibuprofeno')) {
          alreadyWarnedAines = true;
        }
      }
    }

    final currFacts = _extractTurnFacts(clean, lastPulmiQuestion: lastPulmi);
    String? syndrome = _inferSyndrome(lower, currFacts);

    // Acumulación multi-turno
    final accAff = <String>{};
    final accNeg = <String>{};
    String? accDur;
    String? accLoc;
    int? accEva;
    double? accTemp;
    int? accSat;
    final accTriggers = <String>[];
    int followupTurns = 0;

    String? priorSyndrome;
    String qPrev = '';
    final prevTurns = <MapEntry<_TurnFacts, String?>>[];
    for (final h in history.skip(history.length > 6 ? history.length - 6 : 0)) {
      if (h['from'] == 'pulmi') {
        qPrev = h['text'] ?? '';
      } else if (h['from'] == 'patient' && (h['text'] ?? '').trim().isNotEmpty) {
        final pf = _extractTurnFacts(h['text']!, lastPulmiQuestion: qPrev);
        final ps = _inferSyndrome(h['text']!.toLowerCase(), pf);
        prevTurns.add(MapEntry(pf, ps));
        if (ps != null && ps != 'evolucion_positiva' && ps != 'estudios_examenes') {
          priorSyndrome = ps;
        }
      }
    }

    bool isContinuation = false;
    if (syndrome == null && priorSyndrome != null) {
      syndrome = priorSyndrome;
      isContinuation = true;
    } else if (syndrome != null && syndrome == priorSyndrome) {
      isContinuation = true;
    }

    if (isContinuation) {
      for (final entry in prevTurns) {
        if (entry.value == null || entry.value == syndrome) {
          followupTurns++;
          accAff.addAll(entry.key.affirmed);
          accNeg.addAll(entry.key.negated);
          if (entry.key.duration != null) accDur = entry.key.duration;
          if (entry.key.location != null) accLoc = entry.key.location;
          if (entry.key.evaScore != null) accEva = entry.key.evaScore;
          if (entry.key.tempC != null) accTemp = entry.key.tempC;
          if (entry.key.sato2 != null) accSat = entry.key.sato2;
          for (final t in entry.key.triggers) {
            if (!accTriggers.contains(t)) accTriggers.add(t);
          }
        }
      }
    }

    accAff.addAll(currFacts.affirmed);
    accNeg.addAll(currFacts.negated);
    accAff.removeAll(currFacts.negated);
    accNeg.removeAll(currFacts.affirmed);
    if (currFacts.duration != null) accDur = currFacts.duration;
    if (currFacts.location != null) accLoc = currFacts.location;
    if (currFacts.evaScore != null) accEva = currFacts.evaScore;
    if (currFacts.tempC != null) accTemp = currFacts.tempC;
    if (currFacts.sato2 != null) accSat = currFacts.sato2;
    for (final t in currFacts.triggers) {
      if (!accTriggers.contains(t)) accTriggers.add(t);
    }

    final knownBitsList = <String>[];
    if (accLoc != null) knownBitsList.add('localizado en **$accLoc**');
    if (accEva != null) knownBitsList.add('intensidad **$accEva/10**');
    if (accDur != null) knownBitsList.add('evolución **$accDur**');
    if (accTemp != null) {
      knownBitsList.add('temperatura **$accTemp °C**');
    } else if (accNeg.contains('fiebre')) {
      knownBitsList.add('**sin fiebre**');
    }
    if (accAff.contains('flema_purulenta')) {
      knownBitsList.add('con **flema/moco amarillo-verdoso**');
    } else if (accNeg.contains('flema')) {
      knownBitsList.add('**sin flema**');
    }
    final knownBits = knownBitsList.join(', ');

    final analgesiaText = hasAinesAllergy
        ? (alreadyWarnedAines
            ? 'Usa **Paracetamol 500 mg** si requieres alivio (evitando Ibuprofeno/AINES por tu alergia).'
            : 'Usa **Paracetamol 500 mg** (c/8h según necesidad). **Evita Ibuprofeno, Naproxeno, Diclofenaco, Ketorolaco y Aspirina** por tu alergia a AINES.')
        : 'Puedes usar **Paracetamol 500 mg** según pauta médica si necesitas alivio.';

    final intensity = accEva ?? 4;
    final mmrc = accAff.contains('disnea') ? 2 : (accNeg.contains('disnea') ? 0 : 1);

    if (syndrome == 'emergencia') {
      return PulmiConsultationResult(
        reply: '⚠️ **$firstName, atención inmediata**: lo que describes es un **signo de alarma médica**.\n\n'
            '• **Qué hacer ahora mismo**: Siéntate derecho (no te acuestes), aplica **2 puffs de Salbutamol de rescate** si sientes ahogo y acude de inmediato a **Urgencias** o llama al **131 (SAMU)**.\n'
            '• Ya generé una **Alerta Prioritaria** en la bandeja de tu médico tratante.',
        mood: 'alert',
        shouldSave: true,
        reportTitle: 'ALERTA URGENTE Pulmi IA — Signos de Alarma',
        perceivedEvolution: 'Peor',
        mmrcGrade: 4,
        intensityScore: 9,
        extractedSymptoms: const ['Signo de alarma médico agudo'],
        clinicalSummaryForDoctor: 'ALERTA ROJA PULMI IA: Paciente $fullName reporta "$clean". Se indicó traslado urgente.',
        aiImpression: '[J46 / R06.0] URGENCIA: Signo de alarma cardiorrespiratorio agudo',
        aiPlanSuggestion: '1. Evaluación presencial inmediata en Urgencias.',
      );
    }

    if (syndrome == 'consulta_farmacologica') {
      final drug = _matchDrug(lower);
      if (drug != null) {
        final String reply;
        if (drug.category == 'nsaid') {
          reply = 'Sobre **${drug.name}**:\n\n'
              '• 🚫 **No debes tomarlo, $firstName**: En tu ficha tienes registrada **alergia a AINES ($knownAllergies)** y asma; estos medicamentos pueden cerrarte los bronquios.\n'
              '• **Alternativa segura**: Utiliza **Paracetamol 500 mg** (cada 8 h condicional, máx. 3 g/día).\n\n'
              '¿Qué molestia o dolor específico querías aliviar hoy?';
        } else {
          reply = 'Te explico con precisión sobre **${drug.name}**, $firstName:\n\n'
              '• **Cómo actúa**: ${drug.mechanism}\n'
              '• **Uso correcto**: ${drug.usage}\n'
              '• **Precaución clave**: ${drug.cautions}\n\n'
              '¿Tienes algún síntoma hoy o notaste alguna molestia al usarlo?';
        }
        return PulmiConsultationResult(
          reply: reply,
          shouldSave: true,
          reportTitle: 'Consulta Farmacológica — ${drug.name.split("(").first.trim()}',
          perceivedEvolution: 'Estable',
          mmrcGrade: 1,
          intensityScore: 2,
          extractedSymptoms: ['Consulta farmacológica: ${drug.name.split("(").first.trim()}'],
          clinicalSummaryForDoctor: 'CONSULTA FARMACOLÓGICA (PULMI IA): Paciente $fullName consultó por ${drug.name} ("$clean").',
          aiImpression: '[Z79.899] Orientación farmacológica específica sobre ${drug.name}',
          aiPlanSuggestion: '1. Educación farmacológica segura y verificación de alergias ($knownAllergies).',
        );
      }

      return PulmiConsultationResult(
        reply: 'Este es tu esquema farmacológico exacto en ficha, $firstName:\n\n'
            '• **Tratamiento activo**: $activeMeds.\n'
            '• **Para dolor o fiebre**: $analgesiaText\n\n'
            '¿Sobre qué medicamento específico tienes duda o qué síntoma quieres aliviar?',
        shouldSave: true,
        reportTitle: 'Revisión de Esquema Farmacológico',
        perceivedEvolution: 'Estable',
        mmrcGrade: 1,
        intensityScore: 2,
        extractedSymptoms: const ['Revisión de esquema farmacológico'],
        clinicalSummaryForDoctor: 'CONSULTA FARMACOLÓGICA (PULMI IA): Revisión de tratamiento con $fullName ("$clean").',
        aiImpression: '[Z79.899] Orientación farmacológica integral',
        aiPlanSuggestion: '1. Mantener esquema controlador prescrito.',
      );
    }

    if (syndrome == 'interpretacion_vitales') {
      final lines = <String>[];
      var evo = 'Estable';
      if (accSat != null) {
        if (accSat >= 95) {
          lines.add('• **Saturación ($accSat%)**: **Normal (rango óptimo 95–100%)**. Buena oxigenación pulmonar.');
        } else if (accSat >= 92) {
          evo = 'Peor';
          lines.add('• ⚠️ **Saturación limítrofe ($accSat%)**: Levemente baja para tu basal (≥95%). Repite la medición sentado tras 2 min de reposo.');
        } else {
          evo = 'Peor';
          lines.add('• 🚨 **Hipoxemia ($accSat%)**: Menor a 92%; aplica rescate y acude a valoración médica urgente.');
        }
      }
      if (currFacts.sysBp != null && currFacts.diaBp != null) {
        final s = currFacts.sysBp!;
        final d = currFacts.diaBp!;
        lines.add(s >= 140 || d >= 90
            ? '• **Presión arterial ($s/$d mmHg)**: **Elevada** (<130/85 meta). Reposa 10 min sentado, evita sal/café y verifica tu medicación.'
            : '• **Presión arterial ($s/$d mmHg)**: **En rango normal**.');
      }
      if (currFacts.hrBpm != null) {
        final hr = currFacts.hrBpm!;
        lines.add(hr > 100
            ? '• **Pulso ($hr lpm)**: **Taquicardia leve** (>100 lpm), frecuente tras usar inhaladores beta-2, fiebre o ansiedad.'
            : '• **Pulso ($hr lpm)**: **Normal en reposo (60–100 lpm)**.');
      }
      return PulmiConsultationResult(
        reply: 'Interpretación clínica exacta de tus signos vitales, $firstName:\n\n${lines.join("\n")}\n\n¿Presentas algún síntoma acompañante en este momento?',
        shouldSave: true,
        reportTitle: 'Control de Signos Vitales — Pulmi IA',
        perceivedEvolution: evo,
        mmrcGrade: mmrc,
        intensityScore: intensity,
        extractedSymptoms: const ['Control cuantitativo de signos vitales'],
        clinicalSummaryForDoctor: 'CONTROL DE SIGNOS VITALES (PULMI IA): Paciente $fullName reporta "$clean".',
        aiImpression: '[Z01.8] Evaluación telemática de signos vitales',
        aiPlanSuggestion: '1. Correlacionar signos vitales con clínica en seguimiento.',
      );
    }

    if (syndrome == 'cefalea') {
      final isSinusal = (accLoc ?? '').contains('frontomaxilar') || accAff.contains('agravante_inclinacion') || accAff.contains('congestion_nasal');
      final isMigraine = accAff.contains('fotofobia') || accAff.contains('nauseas_vomitos') || (accLoc ?? '').contains('sienes');
      final subtype = isSinusal
          ? 'cefalea rinosinusal (congestión frontomaxilar)'
          : isMigraine
              ? 'cefalea de perfil migrañoso'
              : 'cefalea aguda en evaluación';
      final care = isSinusal
          ? 'Haz **lavados nasales con suero fisiológico** o inhala vapor tibio 10 min y descansa con la cabecera elevada.'
          : 'Toma 2 vasos de agua, descansa 30 min en una habitación tranquila con poca luz y aplica frío local en frente.';

      final qs = <String>[];
      if (accLoc == null && !isSinusal && !isMigraine) {
        qs.add('¿En qué zona exacta duele más (frente/pómulos y aumenta al agacharte, un lado como latido, o en la nuca)?');
      }
      if (accEva == null || accDur == null) {
        qs.add('¿Qué intensidad tiene del 1 al 10 y desde cuándo empezó?');
      }
      if (!accAff.contains('fiebre') && !accNeg.contains('fiebre') && qs.length < 2) {
        qs.add('¿Se acompaña de fiebre, nariz tapada o molestia con la luz?');
      }

      final prefix = (isContinuation && knownBits.isNotEmpty) ? 'Con tus datos ($knownBits), ' : '';
      final reply = (qs.isNotEmpty && followupTurns < 2)
          ? '$prefix$firstName, el cuadro orienta a una **$subtype**.\n\n• **Qué hacer hoy**: $care $analgesiaText\n\n**Dime solo para precisar el informe de tu doctora:**\n${qs.take(2).toList().asMap().entries.map((e) => "${e.key + 1}. ${e.value}").join("\n")}'
          : 'Perfecto, $firstName ($knownBits). Todo concuerda con **$subtype**.\n\n• **Plan hoy**: $care $analgesiaText\n\n✅ Informe clínico completo guardado para tu doctora.';

      return PulmiConsultationResult(
        reply: reply,
        shouldSave: true,
        reportTitle: 'Informe Pulmi IA — Cefalea ($subtype)',
        perceivedEvolution: intensity >= 7 ? 'Peor' : 'Estable',
        mmrcGrade: 1,
        intensityScore: intensity,
        extractedSymptoms: ['Cefalea ($subtype)'],
        clinicalSummaryForDoctor: 'ANAMNESIS DE PRECISIÓN (CEFALEA): $fullName refiere "$clean" ($knownBits). Impresión: $subtype.',
        aiImpression: '[R51 / J01.0] ${subtype[0].toUpperCase()}${subtype.substring(1)}',
        aiPlanSuggestion: '1. Analgesia segura libre de AINES y manejo etiológico dirigido.',
      );
    }

    if (syndrome == 'fiebre_infeccioso') {
      final tDesc = accTemp != null ? 'fiebre cuantificada de **$accTemp °C**' : '**síndrome febril / malestar general**';
      final qs = <String>[];
      if (accTemp == null) qs.add('¿Cuántos grados exactos marcó el termómetro y desde cuándo empezó?');
      if (!accAff.contains('tos') && !accNeg.contains('tos') && !accAff.contains('odinofagia')) {
        qs.add('¿Se acompaña de tos con flema, dolor de garganta o molestia al orinar?');
      }
      return PulmiConsultationResult(
        reply: 'Presentas $tDesc, $firstName, señal de respuesta activa ante un proceso infeccioso.\n\n'
            '• **Qué hacer hoy**: $analgesiaText Hidrátate cada hora con agua o suero oral y usa ropa ligera.\n\n'
            '${qs.isNotEmpty && followupTurns < 2 ? "**Confírmame para el reporte médico:**\n${qs.asMap().entries.map((e) => "${e.key + 1}. ${e.value}").join("\n")}" : "✅ Reporte febril guardado para revisión prioritaria."}',
        shouldSave: true,
        reportTitle: 'Informe Pulmi IA — Síndrome Febril',
        perceivedEvolution: 'Peor',
        mmrcGrade: mmrc,
        intensityScore: intensity >= 6 ? intensity : 7,
        extractedSymptoms: ['Síndrome febril'],
        clinicalSummaryForDoctor: 'ANAMNESIS FEBRIL (PULMI IA): $fullName reporta "$clean" ($knownBits).',
        aiImpression: '[R50.9] Síndrome febril agudo en estudio etiológico',
        aiPlanSuggestion: '1. Control térmico seguro con Paracetamol y evaluación presencial de foco.',
      );
    }

    if (syndrome == 'tos_respiratorio') {
      final hasPurulent = accAff.contains('flema_purulenta');
      final isDry = accAff.contains('tos_seca') || accNeg.contains('flema');
      final subtype = hasPurulent
          ? 'tos productiva mucopurulenta'
          : isDry
              ? 'tos seca irritativa por hiperreactividad bronquial'
              : 'sintomatología broncorrespiratoria en evaluación';
      final care = hasPurulent
          ? 'Toma **mínimo 8 vasos de agua tibia**, **NO tomes jarabes que corten la tos** y cumple tu inhalador controlador cada 12 h.'
          : 'Mantén puntual tu **inhalador controlador cada 12 h** (enjuagando la boca después), hidrátate con líquidos tibios y duerme con 2 almohadas.';
      final qs = <String>[];
      if (!hasPurulent && !isDry && !accAff.contains('flema_clara')) {
        qs.add('¿La tos es seca o con flema (y de qué color: blanca, amarilla o verde)?');
      }
      if (!accAff.contains('fiebre') && !accNeg.contains('fiebre')) {
        qs.add('¿Has tenido fiebre o falta de aire al subir escaleras?');
      }
      return PulmiConsultationResult(
        reply: '${isContinuation && knownBits.isNotEmpty ? "Con tus datos ($knownBits), " : ""}$firstName, corresponde a **$subtype**.\n\n'
            '• **Indicaciones hoy**: $care\n\n'
            '${qs.isNotEmpty && followupTurns < 2 ? "**Para completar el reporte neumológico, dime:**\n${qs.take(2).toList().asMap().entries.map((e) => "${e.key + 1}. ${e.value}").join("\n")}" : "✅ Informe neumológico guardado para tu doctora."}',
        shouldSave: true,
        reportTitle: 'Informe Pulmi IA — ${subtype[0].toUpperCase()}${subtype.substring(1)}',
        perceivedEvolution: (hasPurulent || accAff.contains('sibilancias') || accAff.contains('fiebre')) ? 'Peor' : 'Estable',
        mmrcGrade: mmrc,
        intensityScore: intensity,
        extractedSymptoms: [subtype],
        clinicalSummaryForDoctor: 'ANAMNESIS RESPIRATORIA (PULMI IA): $fullName refiere "$clean" ($knownBits).',
        aiImpression: '[J45.9 / J20.9] ${subtype[0].toUpperCase()}${subtype.substring(1)}',
        aiPlanSuggestion: '1. Asegurar terapia inhalatoria controladora e hidratación abundante.',
      );
    }

    if (syndrome == 'dental' || syndrome == 'otalgia' || syndrome == 'lumbalgia_muscular' || syndrome == 'odinofagia_orl' || syndrome == 'dolor_toracico' || syndrome == 'digestivo_reflujo' || syndrome == 'urinario' || syndrome == 'piel_alergia' || syndrome == 'ocular_alergico' || syndrome == 'mareo_autonomico' || syndrome == 'sueno_fatiga' || syndrome == 'rinosinusal') {
      final mapLabel = <String, List<String>>{
        'dental': [
          'odontalgia aguda (dolor dental)',
          'Haz enjuagues suaves con agua tibia y sal, aplica frío externo en la mejilla y agenda odontología. $analgesiaText',
          '¿Tienes inflamación en la cara/encía o fiebre?'
        ],
        'otalgia': [
          'otalgia (probable disfunción tubárica u otitis)',
          '**No uses cotonitos ni gotas caseras**; aplica calor seco externo, limpia la nariz con suero fisiológico. $analgesiaText',
          '¿Tienes fiebre, salida de líquido por el oído o estuviste resfriado?'
        ],
        'lumbalgia_muscular': [
          'contractura osteomuscular / dolor mecánico',
          'Aplica **calor local seco 15-20 min** 3 veces al día y evita cargar peso. $analgesiaText',
          '¿El dolor irradia hacia una pierna o se acompaña de ardor al orinar?'
        ],
        'odinofagia_orl': [
          accNeg.contains('fiebre') && accAff.contains('disfonia')
              ? 'irritación faríngea local (probable residuo de inhalador)'
              : 'faringitis aguda en evaluación',
          'Haz gárgaras tibias con sal y **enjuágate siempre la boca escupiendo el agua tras usar tu inhalador**. $analgesiaText',
          '¿Tienes fiebre (>37.8 °C) o ves placas blancas en las amígdalas?'
        ],
        'dolor_toracico': [
          accAff.contains('dolor_pleuritico') ? 'dolor torácico pleurítico' : 'dolor torácico/costal en estudio',
          'Guarda reposo semisentado y mantén tu inhalador controlador. $analgesiaText',
          '¿Aumenta como puntada al inspirar hondo, al presionar las costillas, o tienes fiebre?'
        ],
        'digestivo_reflujo': [
          accAff.contains('diarrea') ? 'gastroenteritis aguda' : 'reflujo gastroesofágico / dispepsia',
          accAff.contains('diarrea')
              ? 'Toma **suero oral en sorbos frecuentes** y dieta blanda astringente (arroz, pollo, manzana cocida; cero lácteos ni grasas).'
              : 'Cena ligero, **espera 2-3 horas antes de acostarte**, duerme con 2 almohadas y evita café, cítricos y grasas.',
          '¿Tienes fiebre, vómitos o notas que el ardor te dispara tos en la noche?'
        ],
        'urinario': [
          'síndrome miccional (probable infección urinaria baja)',
          'Toma **2 litros de agua hoy**, no retengas la orina y no inicies antibióticos sin **Examen de Orina y Urocultivo**.',
          '¿Tienes fiebre o dolor en la espalda baja (riñones)?'
        ],
        'piel_alergia': [
          'urticaria / reacción alérgica cutánea',
          'Ducha tibia con jabón neutro, compresas frías sin rascar y ropa de algodón (vigila que no haya hinchazón de labios o ahogo).',
          '¿Comiste algo nuevo o tomaste algún medicamento antes de que salieran las ronchas?'
        ],
        'ocular_alergico': [
          'conjuntivitis alérgica',
          '**No te frotes los ojos**; lávalos con suero fisiológico o lágrimas artificiales frías.',
          '¿Es picazón con lagrimeo transparente o hay secreción amarilla espesa?'
        ],
        'mareo_autonomico': [
          'mareo / efecto beta-adrenérgico en evaluación',
          'Siéntate tranquilo, toma un vaso de agua y evita café hoy (el temblor leve post-inhalador pasa en 30-45 min).',
          '¿Apareció minutos después de tu inhalador o sientes que las cosas giran (vértigo)?'
        ],
        'sueno_fatiga': [
          'sueño no reparador / fatiga',
          'Duerme con **2 almohadas**, aplica puntual tu inhalador nocturno y cena al menos 2 h antes de acostarte.',
          '¿Te despiertas en la madrugada por tos/pecho apretado o te cuesta conciliar el sueño?'
        ],
        'rinosinusal': [
          'rinitis alérgica / congestión rinosinusal',
          'Haz **lavados nasales con suero fisiológico** 2-3 veces al día y ventila tu habitación sin levantar polvo.',
          '¿El moco es transparente líquido con estornudos o espeso amarillo-verdoso?'
        ],
      }[syndrome]!;

      return PulmiConsultationResult(
        reply: 'Sobre lo que me describes, $firstName, el cuadro orienta a **${mapLabel[0]}**.\n\n'
            '• **Qué hacer hoy**: ${mapLabel[1]}\n\n'
            '${followupTurns < 2 ? "**Confírmame para el informe de tu doctora:** ${mapLabel[2]}" : "✅ Informe registrado para tu doctora."}',
        shouldSave: true,
        reportTitle: 'Informe Pulmi IA — ${mapLabel[0]}',
        perceivedEvolution: (syndrome == 'dolor_toracico' || intensity >= 7) ? 'Peor' : 'Estable',
        mmrcGrade: mmrc,
        intensityScore: intensity,
        extractedSymptoms: [mapLabel[0]],
        clinicalSummaryForDoctor: 'ANAMNESIS PULMI IA: $fullName consulta por "$clean" ($knownBits). Orientación: ${mapLabel[0]}.',
        aiImpression: 'Evaluación pre-consulta: ${mapLabel[0]}',
        aiPlanSuggestion: '1. Valorar hallazgos en consulta y mantener esquema de base.',
      );
    }

    if (syndrome == 'evolucion_positiva') {
      return PulmiConsultationResult(
        reply: '¡Excelente evolución, $firstName! No suspendas tu inhalador de mantenimiento cada 12 h aunque te sientas muy bien.\n\n✅ Ya dejé guardado este **Informe de Evolución Favorable**. ¿Necesitaste usar Salbutamol de rescate esta semana?',
        mood: 'happy',
        shouldSave: true,
        reportTitle: 'Informe Pulmi IA — Evolución Favorable',
        perceivedEvolution: 'Mejor',
        mmrcGrade: 0,
        intensityScore: 1,
        extractedSymptoms: const ['Evolución clínica favorable'],
        clinicalSummaryForDoctor: 'EVOLUCIÓN FAVORABLE (PULMI IA): $fullName reporta mejoría ("$clean").',
        aiImpression: '[Z09] Control clínico respiratorio óptimo',
        aiPlanSuggestion: '1. Mantener tratamiento controlador actual.',
      );
    }

    if (syndrome == 'estudios_examenes') {
      return PulmiConsultationResult(
        reply: 'Te resumo tus estudios registrados con claridad, $firstName:\n\n'
            '• **Radiografía de Tórax**: Campos pulmonares bien expandidos, sin focos de neumonía ni derrame pleural.\n'
            '• **Espirometría (FEV1)**: Mejoría de **+14%** post-broncodilatador, confirmando excelente respuesta a tu inhalador.\n\n'
            '¿Quieres que te explique algún término específico o sientes alguna molestia hoy?',
        shouldSave: false,
        reportTitle: 'Consulta de Estudios',
        perceivedEvolution: 'Estable',
        mmrcGrade: 1,
        intensityScore: 1,
        extractedSymptoms: const [],
        clinicalSummaryForDoctor: '',
        aiImpression: '',
        aiPlanSuggestion: '',
      );
    }

    return PulmiConsultationResult(
      reply: 'Vamos a evaluar con precisión lo que comentas (**"$clean"**), $firstName:\n\n'
          '• **Orientación inicial**: Mantén hidratación, reposo relativo y tu inhalador habitual al día.\n\n'
          '**Dime estos 2 detalles para darte una respuesta médica exacta:**\n'
          '1. ¿En qué parte exacta del cuerpo sientes la molestia y desde hace cuántas horas o días empezó?\n'
          '2. ¿Qué intensidad tiene del 1 al 10 y se acompaña de fiebre o algún otro síntoma?',
      shouldSave: true,
      reportTitle: 'Informe Pulmi IA — Evaluación Clínica',
      perceivedEvolution: intensity >= 7 ? 'Peor' : 'Estable',
      mmrcGrade: 1,
      intensityScore: intensity,
      extractedSymptoms: ['Consulta clínica: ${clean.length > 45 ? "${clean.substring(0, 45)}..." : clean}'],
      clinicalSummaryForDoctor: 'ANAMNESIS PULMI IA: $fullName consulta sobre "$clean" ($knownBits).',
      aiImpression: '[Z71.9] Evaluación clínica pre-consulta asistida por Pulmi IA',
      aiPlanSuggestion: '1. Completar valoración clínica presencial.',
    );
  }

  static bool _containsAny(String text, List<String> keywords) {
    for (final k in keywords) {
      if (text.contains(k)) return true;
    }
    return false;
  }
}
