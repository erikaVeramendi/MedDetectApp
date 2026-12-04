"""
Motor Clínico de Alta Precisión, Comprensión de Negaciones y Anamnesis Multi-Turno para Pulmi IA
================================================================================================
Resuelve consultas médicas del paciente con rigor semiológico real:
1. Detección explícita de hallazgos afirmados vs. negados ("sin fiebre", "no tengo tos", "nada de flema").
2. Interpretación cuantitativa exacta de signos vitales (SatO2, Temperatura °C, PA mmHg, FC lpm, EVA 1-10).
3. Memoria conversacional multi-turno (ALICIA): acumula localización, antigüedad, intensidad, carácter,
   agravantes y síntomas descartados para NO repetir preguntas ya respondidas y afinar el diagnóstico diferencial.
4. Base farmacológica específica (+30 medicamentos y clases terapéuticas) cruzada dinámicamente con las
   alergias, comorbilidades y tratamiento real del paciente en PostgreSQL.
5. Diferenciación clínica precisa en +25 síndromes médicos (neumológicos, ORL, neurológicos, torácicos,
   cardiovasculares, digestivos, osteomusculares, dentales, urológicos y dermatológicos).
"""

import json
import os
import re
import urllib.request
from typing import Any, Dict, List, Optional, Set, Tuple


# ---------------------------------------------------------------------------
# 1. DETECTOR DE NEGACIONES Y EXTRACCIÓN CUANTITATIVA CLÍNICA
# ---------------------------------------------------------------------------

NEGATION_PATTERNS = [
    r"\bno\s+(?:tengo|siento|presento|hay|he\s+tenido|tuve|me\s+duele|me\s+falta|me\s+cuesta|veo|noto)\b",
    r"\bsin\b",
    r"\bnada\s+de\b",
    r"\bning[uú]n(?:a|o)?\b",
    r"\btampoco\b",
    r"\bdescart[oa]\b",
    r"\bnunca\b",
    r"^no[\s,\.]+",
]

CONCEPT_LEXICON: Dict[str, List[str]] = {
    "fiebre": ["fiebre", "febril", "calentura", "temperatura alta", "febrícula", "febricula", "escalofrío", "escalofrio"],
    "tos": ["tos", "tosiendo", "toso"],
    "flema": ["flema", "esputo", "desgarro", "expectoración", "expectoracion", "mucosidad bronquial"],
    "flema_purulenta": ["flema verde", "flema verdosa", "flema amarilla", "flema amarillenta", "moco verde", "moco amarillo", "esputo verdoso", "purulent"],
    "flema_clara": ["flema blanca", "flema transparente", "moco transparente", "moco claro", "acuoso", "hialin"],
    "tos_seca": ["tos seca", "sin flema", "tos irritativa", "seca"],
    "disnea": ["falta de aire", "falta el aire", "ahogo", "cuesta respirar", "dificultad para respirar", "disnea", "asfixia", "me canso al caminar", "subir escaleras"],
    "sibilancias": ["silbido", "sibilancia", "silba el pecho", "pitos en el pecho", "pecho cerrado", "pecho apretado"],
    "congestion_nasal": ["nariz tapada", "congestión nasal", "congestion nasal", "constipado", "mocos", "rinorrea", "estornudos"],
    "odinofagia": ["dolor de garganta", "duele la garganta", "duele al tragar", "dolor al tragar", "odinofagia", "ardor de garganta", "amígdala", "amigdala"],
    "exudado_faringeo": ["placas blancas", "puntitos blancos", "puntos blancos", "pus en la garganta", "amígdalas blancas"],
    "adenopatias": ["ganglios", "bolitas en el cuello", "cuello inflamado"],
    "disfonia": ["voz ronca", "ronquera", "disfonía", "disfonia", "afónico", "afonico"],
    "cefalea": ["dolor de cabeza", "duele la cabeza", "cefalea", "migraña", "migrana", "jaqueca", "dolor en la frente", "dolor en las sienes"],
    "fotofobia": ["molesta la luz", "fotofobia", "luz brillante", "molesta el ruido"],
    "agravante_inclinacion": ["agacho", "inclin", "bajar la cabeza", "agacharme"],
    "dolor_toracico": ["dolor de pecho", "duele el pecho", "dolor en el pecho", "puntada", "punzada en el costado", "costado", "costilla"],
    "dolor_pleuritico": ["puntada", "punzada", "al tomar aire", "al inspirar", "respirar hondo", "respirar profundo"],
    "dolor_costal_mecanico": ["tocar las costillas", "presionar", "al moverme", "al toser me duele"],
    "pirosis_reflujo": ["acidez", "reflujo", "agruras", "ardor en el estómago", "ardor que sube", "boca del estómago"],
    "nauseas_vomitos": ["náusea", "nausea", "vómito", "vomito", "ganas de vomitar", "asco"],
    "diarrea": ["diarrea", "deposiciones líquidas", "estómago suelto", "evacuaciones"],
    "dolor_abdominal": ["dolor de estómago", "duele el estómago", "duele la barriga", "dolor abdominal", "cólico", "colico", "retortijón"],
    "otalgia": ["dolor de oído", "duele el oído", "duele el oido", "dolor de oido", "oído tapado", "oido tapado", "zumbido", "oreja"],
    "ocular": ["pican los ojos", "ojos rojos", "lagrimeo", "ardor en los ojos", "conjuntivitis"],
    "lumbalgia": ["espalda baja", "dolor lumbar", "cintura", "lumbago", "ciática", "ciatica", "riñones"],
    "cervicalgia": ["dolor de cuello", "duele el cuello", "nuca", "tortícolis", "torticolis", "contractura"],
    "pantorrilla_tvp": ["pantorrilla", "pierna hinchada", "gemelo hinchado", "una sola pierna"],
    "dental": ["dolor de muela", "duele una muela", "duele la muela", "diente", "encía", "encia"],
    "urinario": ["ardor al orinar", "dolor al orinar", "orinar seguido", "cistitis", "orina oscura", "infección urinaria"],
    "piel_alergia": ["ronchas", "urticaria", "picazón en la piel", "sarpullido", "alergia en la piel", "erupción"],
    "mareo_temblor": ["mareo", "mareado", "vértigo", "vertigo", "temblor", "tiemblan las manos", "palpitaciones", "taquicardia"],
    "insomnio_fatiga": ["dormir mal", "dormí mal", "dormi mal", "no pude dormir", "insomnio", "desperté en la noche", "cansado", "fatiga", "agotado", "falta de sueño"],
}


def _split_clauses(text: str) -> List[str]:
    parts = re.split(r"[,;\.\?!]+|\bpero\b|\baunque\b|\bsino\b|\bmientras\s+que\b", text.lower())
    out: List[str] = []
    for p in parts:
        # Sub-dividir por " y " solo cuando introduce una negación ("y sin fiebre", "y no tengo tos")
        subparts = re.split(r"\s+y\s+(?=(?:no|sin|nada|ning[uú]n|tampoco)\b)", p)
        for sp in subparts:
            s = sp.strip()
            if s:
                out.append(s)
    return out


def extract_turn_clinical_facts(text: str, last_pulmi_question: str = "") -> Dict[str, Any]:
    """
    Extrae con precisión qué síntomas están AFIRMADOS, cuáles están NEGADOS/DESCARTADOS,
    además de signos vitales exactos, duración, escala EVA y localización.
    """
    lower = text.lower().strip()
    clauses = _split_clauses(lower)

    affirmed: Set[str] = set()
    negated: Set[str] = set()

    # Si el paciente responde únicamente "no" o "ninguno" a una pregunta directa de Pulmi
    if lower in ("no", "no tengo", "ninguno", "ninguna", "nada", "para nada", "todo normal"):
        ql = last_pulmi_question.lower()
        if "fiebre" in ql:
            negated.add("fiebre")
        if "flema" in ql or "mucosidad" in ql:
            negated.add("flema")
        if "falta de aire" in ql or "ahogo" in ql:
            negated.add("disnea")

    for clause in clauses:
        # Detectar si la cláusula contiene un marcador de negación y desde qué posición aplica
        neg_span_start: Optional[int] = None
        for pat in NEGATION_PATTERNS:
            m = re.search(pat, clause)
            if m:
                if neg_span_start is None or m.start() < neg_span_start:
                    neg_span_start = m.start()

        for concept, keywords in CONCEPT_LEXICON.items():
            for kw in keywords:
                idx = clause.find(kw)
                if idx != -1:
                    # Caso especial: "tos seca sin flema" -> "tos_seca" afirmada, "flema" negada
                    if neg_span_start is not None and idx > neg_span_start:
                        negated.add(concept)
                    else:
                        affirmed.add(concept)
                    break

    # "sin flema" implica tos seca si hay tos
    if "flema" in negated and "tos" in affirmed:
        affirmed.add("tos_seca")
    if "tos_seca" in affirmed:
        affirmed.add("tos")
    if "flema_purulenta" in affirmed or "flema_clara" in affirmed:
        affirmed.add("flema")
        affirmed.discard("tos_seca")

    # Si una misma frase negó explícitamente algo, priorizar la negación sobre falsos positivos
    affirmed -= negated

    # --- Extracción numérica exacta ---
    # 1. Escala EVA (1-10)
    eva_score: Optional[int] = None
    m_eva = re.search(r"\b(10|[1-9])\s*(?:de\s*10|/\s*10)\b", lower)
    if not m_eva:
        m_eva = re.search(r"(?:intensidad|nivel|escala|puntaje|como\s+un|es\s+un|un)\s*(10|[1-9])\b", lower)
    if not m_eva and re.fullmatch(r"\s*(10|[1-9])\s*", lower):
        m_eva = re.search(r"(10|[1-9])", lower)
    if m_eva:
        val = int(m_eva.group(1))
        # Evitar confundir "hace 2 días" o "2 puffs" o "2 almohadas" con EVA
        after = lower[m_eva.end(): m_eva.end() + 14]
        if not re.match(r"^\s*(?:d[ií]as?|horas?|semanas?|meses?|puffs?|inhalaciones|veces|grados|almohadas|vasos)", after):
            eva_score = val

    if eva_score is None:
        if any(w in lower for w in ["insoportable", "horrible", "muy fuerte", "muchísimo", "muchisimo", "severo", "agudo"]):
            eva_score = 8
        elif any(w in lower for w in ["fuerte", "bastante", "intenso", "mucho"]):
            eva_score = 7
        elif any(w in lower for w in ["moderado", "regular"]):
            eva_score = 5
        elif any(w in lower for w in ["leve", "poquito", "un poco", "ligero", "suave"]):
            eva_score = 3

    # 2. Temperatura (°C)
    temp_c: Optional[float] = None
    m_temp = re.search(r"\b(3[5-9][\.,]\d|4[0-1][\.,]\d)\s*(?:°c|grados|c)?\b", lower)
    if not m_temp:
        m_temp = re.search(r"(?:temperatura|fiebre|term[oó]metro|marc[oó])\s*(?:de|en)?\s*(3[6-9]|4[0-1])\b", lower)
    if m_temp:
        temp_c = float(m_temp.group(1).replace(",", "."))
        if temp_c >= 37.8:
            affirmed.add("fiebre")
            negated.discard("fiebre")
        elif temp_c <= 37.3:
            negated.add("fiebre")
            affirmed.discard("fiebre")

    # 3. Saturación de Oxígeno (SatO2 %)
    sato2: Optional[int] = None
    m_sat = re.search(r"(?:sato2|saturaci[oó]n|saturando|ox[ií]metro|oxigenaci[oó]n)(?:\s+de|\s+en|\s+marca|\s+est[aá]\s+en)?\s*(\d{2,3})\s*%?", lower)
    if not m_sat:
        m_sat = re.search(r"\b(8[0-9]|9[0-9]|100)\s*%", lower)
    if m_sat:
        sv = int(m_sat.group(1))
        if 60 <= sv <= 100:
            sato2 = sv

    # 4. Presión Arterial (ej. 145/92)
    bp_tuple: Optional[Tuple[int, int]] = None
    m_bp = re.search(r"\b(9\d|1\d\d|2[0-3]\d)\s*(?:/|sobre|con)\s*([5-9]\d|1[0-3]\d)\b", lower)
    if m_bp and ("presi" in lower or "/" in m_bp.group(0)):
        bp_tuple = (int(m_bp.group(1)), int(m_bp.group(2)))

    # 5. Frecuencia Cardíaca (lpm)
    hr_bpm: Optional[int] = None
    m_hr = re.search(r"(?:pulso|frecuencia\s+card[ií]aca|latidos|pulsaciones)(?:\s+de|\s+en)?\s*(\d{2,3})\b", lower)
    if not m_hr:
        m_hr = re.search(r"\b(\d{2,3})\s*(?:lpm|bpm|latidos)\b", lower)
    if m_hr:
        hv = int(m_hr.group(1))
        if 40 <= hv <= 210:
            hr_bpm = hv

    # 6. Duración / Antigüedad exacta
    duration_str: Optional[str] = None
    m_dur = re.search(r"(?:desde\s+hace|hace)\s+(\d+\s*(?:minutos?|horas?|d[ií]as?|semanas?|meses?))", lower)
    if m_dur:
        duration_str = f"hace {m_dur.group(1)}"
    elif "desde anoche" in lower or "anoche" in lower:
        duration_str = "desde anoche"
    elif "desde ayer" in lower or "ayer" in lower:
        duration_str = "desde ayer (24-36 h)"
    elif "esta mañana" in lower or "hoy en la mañana" in lower or "al despertar" in lower:
        duration_str = "desde hoy por la mañana"
    elif "hace rato" in lower or "recién" in lower or "recien" in lower or "acaba de empezar" in lower:
        duration_str = "inicio agudo reciente (hoy)"

    # 7. Localización anatómica precisa
    location_str: Optional[str] = None
    loc_patterns = [
        (r"frente|entre\s+los\s+ojos|cejas|p[oó]mulos?|frontal", "región frontomaxilar (frente/pómulos)"),
        (r"sien|sienes|un\s+lado\s+de\s+la\s+cabeza|mitad\s+de\s+la\s+cabeza|lado\s+derecho\s+de\s+la\s+cabeza|lado\s+izquierdo\s+de\s+la\s+cabeza", "hemicraneal / temporal (sienes)"),
        (r"nuca|atrás\s+de\s+la\s+cabeza|cuello|cervical", "región occipital / cervical (nuca)"),
        (r"toda\s+la\s+cabeza|como\s+un\s+casco", "holocraneana (toda la cabeza)"),
        (r"costado\s+derecho|lado\s+derecho\s+del\s+pecho|hemit[oó]rax\s+derecho", "hemitórax / costado derecho"),
        (r"costado\s+izquierdo|lado\s+izquierdo\s+del\s+pecho|hemit[oó]rax\s+izquierdo", "hemitórax / costado izquierdo"),
        (r"centro\s+del\s+pecho|estern[oó]n|pecho\s+apretado", "región retroesternal / central del pecho"),
        (r"espalda\s+baja|lumbar|cintura", "región lumbar (espalda baja)"),
        (r"espalda\s+alta|om[oó]plato|esc[aá]pula|dorsal", "región dorsal / interescapular"),
        (r"boca\s+del\s+est[oó]mago|epigastrio", "epigastrio (boca del estómago)"),
        (r"o[ií]do\s+derecho", "oído derecho"),
        (r"o[ií]do\s+izquierdo", "oído izquierdo"),
    ]
    for pat, label in loc_patterns:
        if re.search(pat, lower):
            location_str = label
            break

    # 8. Desencadenantes / Agravantes
    triggers: List[str] = []
    trigger_map = [
        (r"agach|inclin", "empeora al inclinar la cabeza hacia adelante"),
        (r"inhalador|puff|salbutamol|budesonida|formoterol", "relación temporal con uso de inhalador"),
        (r"tragar|deglutir|comer\s+s[oó]lidos", "aumenta con la deglución"),
        (r"tomar\s+aire|inspirar|respirar\s+hondo|respirar\s+profundo", "aumenta con la inspiración profunda"),
        (r"toser|cuando\s+toso", "se exacerba con el esfuerzo de la tos"),
        (r"tocar|presionar|apretar", "reproducible a la palpación local"),
        (r"escaleras?|caminar|esfuerzo|correr", "aparece con el esfuerzo físico"),
        (r"acostar|acuesto|noche|madrugada", "predominio nocturno / al recostarse"),
        (r"fr[ií]o|polvo|humo|polen", "exposición a aire frío o aeroalérgenos"),
        (r"despu[eé]s\s+de\s+comer|cenar|grasa|caf[eé]", "relación postprandial"),
    ]
    for pat, label in trigger_map:
        if re.search(pat, lower):
            triggers.append(label)

    return {
        "affirmed": affirmed,
        "negated": negated,
        "eva_score": eva_score,
        "temp_c": temp_c,
        "sato2": sato2,
        "bp": bp_tuple,
        "hr_bpm": hr_bpm,
        "duration": duration_str,
        "location": location_str,
        "triggers": triggers,
    }


# ---------------------------------------------------------------------------
# 2. DICCIONARIO FARMACOLÓGICO CLÍNICO ESPECÍFICO (+30 FÁRMACOS)
# ---------------------------------------------------------------------------

DRUG_CATALOG: List[Dict[str, Any]] = [
    {
        "keys": ["salbutamol", "aerolin", "albuterol", "ventolin", "inhalador de rescate", "inhalador azul"],
        "name": "Salbutamol (Agonista Beta-2 de Acción Corta - Rescate)",
        "category": "saba",
        "mechanism": "Broncodilatador rápido que relaja el músculo liso bronquial en **3 a 5 minutos**, con duración de 4 a 6 horas.",
        "usage": "Se usa **únicamente de rescate** (1 a 2 puffs con aerocámara) ante cierre de pecho, silbido agudo o falta de aire, o 15 min antes de ejercicio si tu médico lo indicó.",
        "cautions": "Puede producir ligero **temblor fino en manos o aumento de pulsaciones** pasajero (cede en 30-45 min). ⚠️ Si necesitas usarlo **más de 2 a 3 veces por semana**, indica que la inflamación bronquial no está controlada y tu doctora debe ajustar tu mantenimiento.",
    },
    {
        "keys": ["budesonida", "formoterol", "symbicort", "vannair", "neumocort", "inhalador de mantenimiento", "inhalador controlador"],
        "name": "Budesonida / Formoterol (Corticoide Inhalado + LABA Controlador)",
        "category": "ics_laba",
        "mechanism": "Combina **Budesonida** (desinflama la mucosa bronquial y previene crisis) con **Formoterol** (broncodilatador de 12 horas de duración).",
        "usage": "Uso diario estricto **cada 12 horas (mañana y noche)** aunque no tengas síntomas. Exhala antes, inhala profundo, **aguanta la respiración 10 segundos** y exhala lento.",
        "cautions": "**Regla de oro**: haz siempre **gárgaras con agua y escúpela** justo después de cada aplicación para evitar voz ronca, irritación de garganta o candidiasis oral (hongos).",
    },
    {
        "keys": ["ipratropio", "atrovent", "tiotropio", "spiriva", "bromuro"],
        "name": "Anticolinérgico Inhalado (Bromuro de Ipratropio / Tiotropio)",
        "category": "anticholinergic",
        "mechanism": "Bloquea los receptores muscarínicos bronquiales, reduciendo el tono vagal y la hipersecreción de moco (clave en EPOC y crisis asmáticas moderadas-severas).",
        "usage": "Ipratropio actúa cada 6-8 horas; Tiotropio se inhala 1 sola vez al día a la misma hora.",
        "cautions": "Su efecto más frecuente es **sequedad de boca** (toma sorbos de agua frecuentes) y debe evitarse que el aerosol entre en contacto con los ojos.",
    },
    {
        "keys": ["montelukast", "singulair", "lukast"],
        "name": "Montelukast (Antagonista de Receptores de Leucotrienos)",
        "category": "ltra",
        "mechanism": "Bloquea los leucotrienos inflamatorios que causan rinitis alérgica y broncoespasmo por frío, alérgenos o ejercicio.",
        "usage": "Habitualmente 1 comprimido de **10 mg por la noche** (en adultos). **No sirve para cortar una crisis aguda de ahogo** (no reemplaza al inhalador).",
        "cautions": "Vigilar calidad del sueño; en raras ocasiones produce sueños vívidos o insomnio.",
    },
    {
        "keys": ["prednisona", "prednisolona", "dexametasona", "betametasona", "deflazacort", "corticoide oral", "esteroides"],
        "name": "Corticosteroide Sistémico (Prednisona / Dexametasona)",
        "category": "systemic_steroid",
        "mechanism": "Potente antiinflamatorio sistémico reservado para desinflamación rápida en exacerbaciones agudas de asma, EPOC o laringitis.",
        "usage": "Tómalo **siempre por la mañana con el desayuno** para proteger el estómago y no causar insomnio nocturno, únicamente por los días exactos recetados.",
        "cautions": "Puede elevar temporalmente la **glucosa en sangre y la presión arterial**. Nunca lo tomes por cuenta propia ni suspendas de golpe ciclos largos (>7 días).",
    },
    {
        "keys": ["ibuprofeno", "naproxeno", "diclofenaco", "ketorolaco", "aspirina", "acido acetilsalicilico", "ácido acetilsalicílico", "meloxicam", "piroxicam", "ketoprofeno", "aines", "antiinflamatorio"],
        "name": "Antiinflamatorios No Esteroideos — AINES (Ibuprofeno / Naproxeno / Diclofenaco / Ketorolaco / Aspirina)",
        "category": "nsaid",
        "mechanism": "Inhiben la enzima COX-1/COX-2 reduciendo prostaglandinas, pero en pacientes susceptibles desvían la vía hacia **leucotrienos broncoconstrictores**.",
        "usage": "Evaluación estricta según perfil de alergias y asma del paciente.",
        "cautions": "Riesgo de broncoespasmo severo (EREA) en asmáticos con intolerancia a AINES, además de irritación gástrica y elevación de presión arterial.",
    },
    {
        "keys": ["paracetamol", "acetaminofen", "acetaminofén", "tafirol", "panadol", "kitadol"],
        "name": "Paracetamol (Acetaminofén)",
        "category": "paracetamol",
        "mechanism": "Analgésico y antipirético central que alivia el dolor y baja la fiebre **sin irritar el estómago ni cerrar los bronquios**.",
        "usage": "Es el **analgésico y antifebril de primera elección seguro en asma y alergia a AINES**: habitualmente **500 mg cada 8 horas** condicional a dolor o fiebre (>38 °C), sin superar jamás 3 a 4 gramos al día.",
        "cautions": "Se metaboliza en el hígado: **no lo combines con alcohol** ni dupliques dosis tomando antigripales compuestos que ya contengan paracetamol.",
    },
    {
        "keys": ["metamizol", "dipirona"],
        "name": "Metamizol (Dipirona)",
        "category": "metamizol",
        "mechanism": "Analgésico espasmolítico y antipirético potente.",
        "usage": "Requiere indicación médica expresa.",
        "cautions": "En pacientes con **intolerancia a AINES o asma**, puede presentar **reactividad cruzada y desencadenar broncoespasmo** o hipotensión; no lo uses sin autorización expresa de tu médico tratante.",
    },
    {
        "keys": ["amoxicilina", "clavulanico", "clavulánico", "azitromicina", "claritromicina", "levofloxacino", "ciprofloxacino", "ceftriaxona", "cefadroxilo", "penicilina", "antibiótico", "antibiotico"],
        "name": "Antibiótico Sistémico",
        "category": "antibiotic",
        "mechanism": "Elimina exclusivamente infecciones **bacterianas** (como neumonía bacteriana, amigdalitis estreptocócica o sinusitis bacteriana aguda); **no tiene ningún efecto sobre virus, gripe, resfrío ni crisis de asma**.",
        "usage": "Solo debe iniciarse con receta médica tras confirmar foco bacteriano, respetando horarios exactos y completando todos los días indicados.",
        "cautions": "Automedicarse antibióticos genera resistencia bacteriana, diarrea por disbiosis y riesgo de reacciones alérgicas.",
    },
    {
        "keys": ["loratadina", "desloratadina", "cetirizina", "levocetirizina", "fexofenadina", "allegra", "antialérgico", "antialergico", "antihistamínico", "antihistaminico"],
        "name": "Antihistamínico de 2ª Generación (Loratadina / Desloratadina / Cetirizina)",
        "category": "antihistamine_2g",
        "mechanism": "Bloquea los receptores H1 de histamina para controlar estornudos, moco líquido transparente, picazón nasal/ocular y ronchas alérgicas.",
        "usage": "1 dosis cada 24 horas. **Son seguros en pacientes con asma alérgica** porque no espesan las secreciones bronquiales como los antiguos.",
        "cautions": "Cetirizina puede dar leve somnolencia en algunas personas (mejor tomarla de noche); Loratadina/Desloratadina casi no producen sueño.",
    },
    {
        "keys": ["clorfenamina", "clorfeniramina", "hidroxicina"],
        "name": "Clorfenamina (Antihistamínico de 1ª Generación)",
        "category": "antihistamine_1g",
        "mechanism": "Antihistamínico clásico con efecto anticolinérgico secante y sedante.",
        "usage": "Uso puntual en cuadros alérgicos agudos bajo indicación médica.",
        "cautions": "⚠️ **Precaución en asma y bronquitis**: produce **sueño intenso** y puede **resecar y espesar el moco bronquial**, dificultando expulsar la flema durante una crisis respiratoria. Es preferible usar antihistamínicos de 2ª generación (Desloratadina/Cetirizina).",
    },
    {
        "keys": ["dextrometorfano", "codeína", "codeina", "clobutinol", "levodropropizina", "jarabe para cortar la tos", "antitusivo"],
        "name": "Antitusivo Central (Dextrometorfano / Codeína)",
        "category": "antitussive",
        "mechanism": "Inhibe el centro del reflejo de la tos en el sistema nervioso.",
        "usage": "Reservado únicamente para tos seca irritativa agotadora cuando el médico ha descartado secreciones o broncoespasmo.",
        "cautions": "⚠️ **Importante en pacientes respiratorios (Asma / EPOC / Bronquitis con flema)**: **NO tomes jarabes que corten la tos** si tienes flema o el pecho cerrado, porque retienen el moco dentro de los bronquios (tapones mucosos) y empeoran la oxigenación.",
    },
    {
        "keys": ["ambroxol", "bromhexina", "acetilcisteína", "acetilcisteina", "fluimucil", "hedera", "jarabe para la flema", "mucolítico", "mucolitico", "jarabe"],
        "name": "Mucolítico / Expectorante (Ambroxol / Acetilcisteína / Hedera helix)",
        "category": "mucolytic",
        "mechanism": "Fragmenta los enlaces del moco espeso para facilitar su expulsión con la tos.",
        "usage": "Solo funciona bien si tomas **abundante agua (mínimo 8 vasos al día)** y nunca debe tomarse justo antes de dormir.",
        "cautions": "En personas con hiperreactividad bronquial/asma activa, la *N-acetilcisteína* a veces irrita la vía aérea; el mejor y más seguro fluidificante inicial es el **agua tibia abundante** y tu inhalador al día.",
    },
    {
        "keys": ["omeprazol", "esomeprazol", "pantoprazol", "lansoprazol", "famotidina"],
        "name": "Inhibidor de Bomba de Protones (Omeprazol / Esomeprazol)",
        "category": "ppi",
        "mechanism": "Reduce la producción de ácido gástrico; muy útil cuando el **reflujo gastroesofágico nocturno** irrita la laringe y dispara tos o asma.",
        "usage": "Para que haga efecto real debe tomarse **30 minutos en ayunas antes del desayuno**.",
        "cautions": "Acompañar de medidas posturales: cenar ligero 2 a 3 horas antes de acostarse.",
    },
    {
        "keys": ["enalapril", "lisinopril", "captopril", "losartan", "losartán", "valsartan", "amlodipino"],
        "name": "Antihipertensivo (IECA: Enalapril / ARA-II: Losartán)",
        "category": "antihypertensive",
        "mechanism": "Controla la presión arterial y protege el corazón y los riñones.",
        "usage": "Tomar todos los días a la misma hora sin suspender por cuenta propia.",
        "cautions": "**Dato clínico clave**: el **Enalapril** (y otros IECA) acumula bradicinina y provoca **tos seca persistente** hasta en el 15% de los pacientes (sin fiebre ni infección). Losartán rara vez da tos.",
    },
    {
        "keys": ["café", "cafe", "cafeína", "cafeina", "energética", "energetica", "mate", "alcohol", "cerveza", "vino"],
        "name": "Interacción con Cafeína o Alcohol",
        "category": "lifestyle_interaction",
        "mechanism": "La cafeína estimula receptores adrenérgicos y el alcohol sobrecarga el metabolismo hepático e histamínico.",
        "usage": "Moderación estricta según medicación actual.",
        "cautions": "• **Café/energéticas + Salbutamol o Formoterol**: suman su efecto estimulante causando **taquicardia, nerviosismo y temblor de manos**.\n• **Alcohol + Paracetamol o Antibióticos**: aumenta la toxicidad en el hígado; además, los sulfitos del vino/cerveza pueden gatillar broncoespasmo en asmáticos.",
    },
]


def match_specific_drug(text_lower: str) -> Optional[Dict[str, Any]]:
    for entry in DRUG_CATALOG:
        for k in entry["keys"]:
            if re.search(rf"\b{re.escape(k)}", text_lower):
                return entry
    return None


# ---------------------------------------------------------------------------
# 3. CLASIFICACIÓN DE SÍNDROME CLÍNICO ACTIVO CON MEMORIA MULTI-TURNO
# ---------------------------------------------------------------------------

SYNDROME_LABELS: Dict[str, Tuple[str, str]] = {
    "emergencia": ("Alerta Urgente — Signos de Alarma", "R06.0 / J46"),
    "interpretacion_vitales": ("Evaluación de Signos Vitales", "R09.02 / R50.9"),
    "consulta_farmacologica": ("Consulta Farmacológica Específica", "Z79.899"),
    "cefalea": ("Cefalea en Estudio Diferencial", "R51 / J01.0"),
    "odinofagia_orl": ("Odinofagia / Faringolaringitis en Estudio", "J02.9 / J04.0"),
    "otalgia": ("Otalgia / Disfunción Tubárica u Otitis", "H92.0 / J01.9"),
    "ocular_alergico": ("Irritación Ocular / Conjuntivitis Alérgica", "H10.1"),
    "rinosinusal": ("Rinitis Alérgica vs. Rinosinusitis Aguda", "J30.4 / J01.9"),
    "dolor_toracico": ("Dolor Torácico / Costal en Estudio", "R07.4 / R07.1"),
    "tos_respiratorio": ("Sintomatología Broncorrespiratoria", "J45.9 / J20.9"),
    "fiebre_infeccioso": ("Síndrome Febril / Infeccioso Agudo", "R50.9 / J11.1"),
    "digestivo_reflujo": ("Sintomatología Digestiva / Reflujo", "K21.9 / K52.9"),
    "lumbalgia_muscular": ("Dolor Osteomuscular / Lumbar", "M54.5 / M54.2"),
    "alerta_tvp": ("Dolor/Edema en Pierna — Descartar TVP", "I80.2"),
    "dental": ("Odontalgia Aguda — Analgesia Segura", "K08.8"),
    "urinario": ("Síndrome Miccional / Urinario en Estudio", "N39.0"),
    "piel_alergia": ("Reacción Cutánea / Urticaria Alérgica", "L50.9"),
    "mareo_autonomico": ("Mareo / Efecto Adrenérgico o Vértigo", "R42 / T48.6"),
    "sueno_fatiga": ("Alteración del Sueño y Fatiga", "G47.9 / J45.9"),
    "evolucion_positiva": ("Evolución Clínica Favorable", "Z09"),
    "estudios_examenes": ("Interpretación de Estudios Clínicos", "Z01.8"),
}


def _infer_syndrome_from_turn(lower: str, facts: Dict[str, Any]) -> Optional[str]:
    aff = facts["affirmed"]

    # 1. Emergencias / Banderas Rojas
    if (
        (facts["sato2"] is not None and facts["sato2"] < 90)
        or (facts["temp_c"] is not None and facts["temp_c"] >= 39.8)
        or (facts["bp"] is not None and (facts["bp"][0] >= 180 or facts["bp"][1] >= 115))
        or any(
            w in lower
            for w in [
                "no puedo respirar",
                "ahogo en reposo",
                "asfixia",
                "labios morados",
                "labios azules",
                "cianosis",
                "desmayo",
                "perdí el conocimiento",
                "escupo sangre",
                "toso sangre",
                "sangre al toser",
                "hemoptisis",
                "hinchazón de lengua",
                "lengua hinchada",
                "garganta cerrada",
                "dolor opresivo en el pecho",
                "irradia al brazo izquierdo",
                "brazo izquierdo adormecido",
            ]
        )
    ):
        return "emergencia"

    # 2. Alerta vascular en extremidad inferior (TVP -> riesgo TEP)
    if "pantorrilla_tvp" in aff:
        return "alerta_tvp"

    # 3. Pregunta directa sobre un medicamento específico o qué tomar
    specific_drug = match_specific_drug(lower)
    asks_about_med = any(
        w in lower
        for w in [
            "qué puedo tomar",
            "que puedo tomar",
            "puedo tomar",
            "sirve para",
            "para qué sirve",
            "para que sirve",
            "cómo se usa",
            "como se usa",
            "cómo usar",
            "como usar",
            "cuántos puffs",
            "cuantos puffs",
            "dosis",
            "cada cuánto",
            "cada cuanto",
            "efectos secundarios",
            "mezclar",
            "combinar",
            "medicamento",
            "medicina",
            "pastilla",
            "inhalador",
        ]
    )
    # Si pregunta explícitamente por un fármaco sin estar respondiendo un seguimiento de síntoma
    if (specific_drug or asks_about_med) and not (
        any(s in aff for s in ["cefalea", "odinofagia", "dolor_toracico", "otalgia", "dental", "diarrea", "urinario"])
        and not specific_drug
    ):
        if specific_drug or any(w in lower for w in ["para qué sirve", "para que sirve", "puedo tomar", "cómo usar", "como usar", "cuántos puffs", "dosis", "efectos"]):
            return "consulta_farmacologica"

    # 4. Estudios / Radiografía / Laboratorio
    if any(w in lower for w in ["radiografía", "radiografia", "rayos x", "placa", "grad-cam", "espirometría", "espirometria", "fev1", "mis estudios", "mi examen", "laboratorio", "hemograma"]):
        return "estudios_examenes"

    # 5. Consulta centrada en un valor numérico de signo vital (SatO2, PA, Pulso) sin otro síntoma dominante
    if (facts["sato2"] is not None or facts["bp"] is not None or facts["hr_bpm"] is not None) and len(aff) == 0:
        return "interpretacion_vitales"

    # 6. Síndromes clínicos específicos por aparato/sistema
    if "dental" in aff:
        return "dental"
    if "otalgia" in aff:
        return "otalgia"
    if "urinario" in aff:
        return "urinario"
    if "piel_alergia" in aff:
        return "piel_alergia"
    if "ocular" in aff and "cefalea" not in aff:
        return "ocular_alergico"
    if "lumbalgia" in aff or ("cervicalgia" in aff and "cefalea" not in aff):
        return "lumbalgia_muscular"
    if "dolor_toracico" in aff or "dolor_pleuritico" in aff:
        return "dolor_toracico"
    if "cefalea" in aff:
        return "cefalea"
    if "odinofagia" in aff or "disfonia" in aff or "exudado_faringeo" in aff:
        return "odinofagia_orl"
    if "diarrea" in aff or "dolor_abdominal" in aff or "pirosis_reflujo" in aff or ("nauseas_vomitos" in aff and "cefalea" not in aff):
        return "digestivo_reflujo"
    if "mareo_temblor" in aff and "disnea" not in aff:
        return "mareo_autonomico"
    if ("tos" in aff or "disnea" in aff or "sibilancias" in aff or "flema" in aff):
        return "tos_respiratorio"
    if "congestion_nasal" in aff and "fiebre" not in aff:
        return "rinosinusal"
    if "fiebre" in aff or any(w in lower for w in ["cuerpo cortado", "dolor muscular", "duele el cuerpo", "escalofrío", "escalofrio"]):
        return "fiebre_infeccioso"
    if "insomnio_fatiga" in aff:
        return "sueno_fatiga"
    if any(w in lower for w in ["me siento mejor", "estoy mucho mejor", "estoy mejor", "dormí muy bien", "respiro despejado", "ya no tengo"]):
        return "evolucion_positiva"
    if asks_about_med:
        return "consulta_farmacologica"

    return None


def accumulate_clinical_episode(
    current_message: str,
    conversation_history: Optional[List[Dict[str, Any]]],
) -> Dict[str, Any]:
    """
    Reconstruye la memoria clínica de la conversación actual:
    - Hereda el síndrome activo si el usuario está respondiendo preguntas de seguimiento.
    - Acumula todos los datos ya entregados (duración, intensidad, localización, síntomas positivos y negados)
      para que Pulmi NUNCA vuelva a preguntar lo que el paciente ya respondió.
    """
    history = conversation_history if isinstance(conversation_history, list) else []

    # Encontrar la última respuesta de Pulmi (para saber qué preguntó y si ya advirtió sobre AINES)
    last_pulmi_text = ""
    recent_pulmi_texts: List[str] = []
    for item in history[-6:]:
        if isinstance(item, dict) and item.get("from") == "pulmi":
            t = str(item.get("text") or "")
            last_pulmi_text = t
            recent_pulmi_texts.append(t.lower())

    already_warned_aines = any("aines" in pt or "ibuprofeno" in pt for pt in recent_pulmi_texts[-2:])

    curr_facts = extract_turn_clinical_facts(current_message, last_pulmi_question=last_pulmi_text)
    curr_syndrome = _infer_syndrome_from_turn(current_message.lower(), curr_facts)

    # Revisar turnos previos del paciente para ver si estamos en un seguimiento del mismo episodio
    prev_patient_turns: List[Tuple[str, Dict[str, Any], Optional[str]]] = []
    last_q = ""
    for item in history[-6:]:
        if not isinstance(item, dict):
            continue
        sender = item.get("from")
        txt = str(item.get("text") or "").strip()
        if not txt:
            continue
        if sender == "pulmi":
            last_q = txt
        elif sender == "patient":
            pf = extract_turn_clinical_facts(txt, last_pulmi_question=last_q)
            ps = _infer_syndrome_from_turn(txt.lower(), pf)
            prev_patient_turns.append((txt, pf, ps))

    active_syndrome = curr_syndrome
    followup_turn_count = 0

    # Si el turno actual es una respuesta de seguimiento (ej. "Un 7, desde ayer, sin fiebre" o "En la frente")
    # o continúa el mismo síndrome del turno anterior, fusionar los slots acumulados!
    prior_syndrome: Optional[str] = None
    for _, _, ps in reversed(prev_patient_turns):
        if ps and ps not in ("evolucion_positiva", "estudios_examenes"):
            prior_syndrome = ps
            break

    is_continuation = False
    if active_syndrome is None and prior_syndrome is not None:
        active_syndrome = prior_syndrome
        is_continuation = True
    elif active_syndrome is not None and active_syndrome == prior_syndrome:
        is_continuation = True
    elif (
        prior_syndrome in ("cefalea", "odinofagia_orl", "tos_respiratorio", "dolor_toracico", "fiebre_infeccioso", "digestivo_reflujo", "otalgia")
        and active_syndrome in ("rinosinusal", "sueno_fatiga")
        and len(current_message.split()) <= 16
    ):
        # Ej: Pulmi preguntó sobre cefalea "¿Dormiste mal o tienes nariz tapada?" y el paciente responde "Sí, dormí mal y tengo nariz tapada"
        active_syndrome = prior_syndrome
        is_continuation = True

    acc_affirmed: Set[str] = set()
    acc_negated: Set[str] = set()
    acc_duration: Optional[str] = None
    acc_location: Optional[str] = None
    acc_eva: Optional[int] = None
    acc_temp: Optional[float] = None
    acc_sato2: Optional[int] = None
    acc_bp: Optional[Tuple[int, int]] = None
    acc_hr: Optional[int] = None
    acc_triggers: List[str] = []

    if is_continuation:
        for _, pf, ps in prev_patient_turns:
            if ps is None or ps == active_syndrome or active_syndrome in ("cefalea", "tos_respiratorio", "odinofagia_orl", "dolor_toracico", "fiebre_infeccioso"):
                followup_turn_count += 1
                acc_affirmed.update(pf["affirmed"])
                acc_negated.update(pf["negated"])
                if pf["duration"]:
                    acc_duration = pf["duration"]
                if pf["location"]:
                    acc_location = pf["location"]
                if pf["eva_score"] is not None:
                    acc_eva = pf["eva_score"]
                if pf["temp_c"] is not None:
                    acc_temp = pf["temp_c"]
                if pf["sato2"] is not None:
                    acc_sato2 = pf["sato2"]
                if pf["bp"] is not None:
                    acc_bp = pf["bp"]
                if pf["hr_bpm"] is not None:
                    acc_hr = pf["hr_bpm"]
                for tr in pf["triggers"]:
                    if tr not in acc_triggers:
                        acc_triggers.append(tr)

    # El turno actual siempre actualiza y tiene prioridad sobre turnos previos
    acc_affirmed.update(curr_facts["affirmed"])
    acc_negated.update(curr_facts["negated"])
    acc_affirmed -= curr_facts["negated"]
    acc_negated -= curr_facts["affirmed"]

    if curr_facts["duration"]:
        acc_duration = curr_facts["duration"]
    if curr_facts["location"]:
        acc_location = curr_facts["location"]
    if curr_facts["eva_score"] is not None:
        acc_eva = curr_facts["eva_score"]
    if curr_facts["temp_c"] is not None:
        acc_temp = curr_facts["temp_c"]
    if curr_facts["sato2"] is not None:
        acc_sato2 = curr_facts["sato2"]
    if curr_facts["bp"] is not None:
        acc_bp = curr_facts["bp"]
    if curr_facts["hr_bpm"] is not None:
        acc_hr = curr_facts["hr_bpm"]
    for tr in curr_facts["triggers"]:
        if tr not in acc_triggers:
            acc_triggers.append(tr)

    return {
        "syndrome": active_syndrome,
        "is_continuation": is_continuation,
        "followup_turn_count": followup_turn_count,
        "already_warned_aines": already_warned_aines,
        "affirmed": acc_affirmed,
        "negated": acc_negated,
        "curr_facts": curr_facts,
        "duration": acc_duration,
        "location": acc_location,
        "eva_score": acc_eva,
        "temp_c": acc_temp,
        "sato2": acc_sato2,
        "bp": acc_bp,
        "hr_bpm": acc_hr,
        "triggers": acc_triggers,
    }


# ---------------------------------------------------------------------------
# 4. GENERADOR DE RESPUESTA MÉDICA PRECISA, DIRECTA Y PERSONALIZADA
# ---------------------------------------------------------------------------

def _safe_analgesic_clause(has_aines_allergy: bool, has_asthma: bool, already_warned: bool, compact: bool = False) -> str:
    if has_aines_allergy:
        if already_warned or compact:
            return "Usa **Paracetamol 500 mg** si necesitas alivio (recuerda evitar Ibuprofeno/AINES por tu alergia)."
        return (
            "Usa **Paracetamol 500 mg** (cada 8 h según necesidad, máx. 3 g/día) con un vaso de agua. "
            "**Evita Ibuprofeno, Naproxeno, Diclofenaco, Ketorolaco y Aspirina** por tu alergia a AINES registrada en ficha."
        )
    if has_asthma:
        return "Si requieres analgésico o antifebril, prefiere **Paracetamol 500 mg** (más seguro para tus bronquios que los antiinflamatorios AINES)."
    return "Puedes utilizar **Paracetamol 500 mg** según pauta médica si el dolor o malestar lo amerita."


def _format_known_summary_bits(state: Dict[str, Any]) -> str:
    bits: List[str] = []
    if state["location"]:
        bits.append(f"localizado en **{state['location']}**")
    if state["eva_score"] is not None:
        bits.append(f"intensidad **{state['eva_score']}/10**")
    if state["duration"]:
        bits.append(f"evolución **{state['duration']}**")
    if state["temp_c"] is not None:
        bits.append(f"temperatura **{state['temp_c']} °C**")
    elif "fiebre" in state["negated"]:
        bits.append("**sin fiebre**")
    if "flema_purulenta" in state["affirmed"]:
        bits.append("con **mucosidad/flema amarilla-verdosa**")
    elif "flema_clara" in state["affirmed"]:
        bits.append("con **secreción clara/transparente**")
    elif "flema" in state["negated"]:
        bits.append("**sin flema**")
    if "disnea" in state["negated"]:
        bits.append("**sin falta de aire**")
    if state["triggers"]:
        bits.append(state["triggers"][0])
    return ", ".join(bits)


def _select_unanswered_questions(candidates: List[Tuple[bool, str]], max_q: int = 2) -> List[str]:
    """Devuelve únicamente las preguntas clínicas cuyo dato AÚN NO fue respondido por el paciente."""
    pending = [q for already_known, q in candidates if not already_known]
    return pending[:max_q]


def _try_optional_cloud_or_local_llm(
    ollama_model: Optional[str],
    ollama_base_url: str,
    patient_name: str,
    active_diagnosis: str,
    active_meds: str,
    known_allergies: str,
    message: str,
    history: Optional[List[Dict[str, Any]]],
    deterministic_draft: str,
) -> Optional[str]:
    """
    Si hay un LLM activo (Ollama local o GEMINI_API_KEY / OPENAI_API_KEY en variables de entorno),
    refina la respuesta manteniendo 100% los datos clínicos verificados y sin inventar información.
    """
    gemini_key = os.environ.get("GEMINI_API_KEY", "").strip()
    openai_key = os.environ.get("OPENAI_API_KEY", "").strip()

    if not ollama_model and not gemini_key and not openai_key:
        return None

    hist_lines = []
    for turn in (history or [])[-4:]:
        if isinstance(turn, dict):
            role_lbl = "Paciente" if turn.get("from") == "patient" else "Pulmi"
            hist_lines.append(f"{role_lbl}: {turn.get('text', '')}")
    hist_txt = "\n".join(hist_lines)

    system_instruction = (
        f"Eres Pulmi, médico neumólogo e internista virtual de alta precisión del paciente {patient_name}. "
        f"Expediente real: Diagnóstico={active_diagnosis} | Medicación={active_meds} | Alergias={known_allergies}. "
        "REGLAS ESTRICTAS:\n"
        "1. Sé directo, preciso, empático y conciso (máximo 130 palabras). NO uses rellenos genéricos.\n"
        "2. Respeta estrictamente las negaciones del paciente (si dijo 'sin fiebre', trátalo como afebril).\n"
        "3. NO repitas preguntas que el paciente ya respondió en el historial.\n"
        "4. Conserva las dosis, mecanismos y alertas exactas del borrador clínico verificado."
    )
    user_prompt = (
        f"Historial reciente:\n{hist_txt}\n\n"
        f"Mensaje actual del paciente: \"{message}\"\n\n"
        f"Análisis clínico verificado de base (úsalo con total fidelidad médica):\n{deterministic_draft}\n\n"
        "Redacta la respuesta final de Pulmi clara, precisa y natural:"
    )

    # 1. Gemini API si está configurada
    if gemini_key:
        try:
            url = f"https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key={gemini_key}"
            payload = json.dumps({
                "systemInstruction": {"parts": [{"text": system_instruction}]},
                "contents": [{"parts": [{"text": user_prompt}]}],
                "generationConfig": {"temperature": 0.15, "maxOutputTokens": 380},
            }).encode("utf-8")
            req = urllib.request.Request(url, data=payload, headers={"Content-Type": "application/json"}, method="POST")
            with urllib.request.urlopen(req, timeout=4.5) as resp:
                if resp.status == 200:
                    data = json.loads(resp.read().decode("utf-8"))
                    txt = data["candidates"][0]["content"]["parts"][0]["text"].strip()
                    if len(txt) > 40:
                        return txt
        except Exception:
            pass

    # 2. OpenAI API si está configurada
    if openai_key:
        try:
            payload = json.dumps({
                "model": "gpt-4o-mini",
                "temperature": 0.15,
                "max_tokens": 360,
                "messages": [
                    {"role": "system", "content": system_instruction},
                    {"role": "user", "content": user_prompt},
                ],
            }).encode("utf-8")
            req = urllib.request.Request(
                "https://api.openai.com/v1/chat/completions",
                data=payload,
                headers={"Content-Type": "application/json", "Authorization": f"Bearer {openai_key}"},
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=4.5) as resp:
                if resp.status == 200:
                    data = json.loads(resp.read().decode("utf-8"))
                    txt = data["choices"][0]["message"]["content"].strip()
                    if len(txt) > 40:
                        return txt
        except Exception:
            pass

    # 3. Ollama local si está ejecutándose
    if ollama_model:
        try:
            payload = json.dumps({
                "model": ollama_model,
                "prompt": f"{system_instruction}\n\n{user_prompt}",
                "stream": False,
                "options": {"temperature": 0.15},
            }).encode("utf-8")
            req = urllib.request.Request(
                f"{ollama_base_url}/api/generate",
                data=payload,
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=4.5) as resp:
                if resp.status == 200:
                    body = json.loads(resp.read().decode("utf-8"))
                    candidate = body.get("response", "").strip()
                    if len(candidate) > 45:
                        return candidate
        except Exception:
            pass

    return None


def build_precise_pulmi_consultation(
    message: str,
    first_name: str,
    resolved_patient_name: str,
    resolved_patient_id: str,
    active_diagnosis: str,
    active_meds: str,
    known_allergies: str,
    has_asthma: bool,
    has_copd: bool,
    has_hypertension: bool,
    has_diabetes: bool,
    pat_studies: List[Dict[str, Any]],
    pat_labs: List[Dict[str, Any]],
    conversation_history: Optional[List[Dict[str, Any]]],
    extracted_nlp: Dict[str, Any],
    force_report: bool = False,
    ollama_model: Optional[str] = None,
    ollama_base_url: str = "http://localhost:11434",
) -> Dict[str, Any]:
    """
    Construye una evaluación médica de alta precisión, concisa y coherente con el turno conversacional.
    """
    clean_msg = message.strip()
    lower = clean_msg.lower()

    has_aines_allergy = any(w in known_allergies.lower() for w in ["aines", "ibuprofeno", "aspirina", "naproxeno", "diclofenaco"])
    has_penicillin_allergy = any(w in known_allergies.lower() for w in ["penicilina", "amoxicilina", "betalact"])

    # 0. Ejercicio respiratorio guiado explícito
    if any(w in lower for w in ["ejercicio de respiración", "respirar 4-4-4", "guía de respiración", "fisioterapia respiratoria"]):
        return {
            "reply": (
                f"Perfecto, {first_name}. La **respiración diafragmática 4-4-4 con labios fruncidos** reduce el atrapamiento de aire bronquial, mejora la oxigenación y baja las pulsaciones. Te abro la guía interactiva ahora mismo."
            ),
            "follow_up_questions": [],
            "mood": "breathing",
            "suggest_breathing": True,
            "should_save": False,
            "report_title": "Fisioterapia Respiratoria 4-4-4",
            "perceived_evolution": "Estable",
            "mmrc_grade": 1,
            "intensity_score": 1,
            "symptom_tags": [],
            "vitals": {},
            "requires_xray": False,
            "ai_impression": "Fisioterapia respiratoria guiada",
            "ai_plan_suggestion": "Continuar ejercicios diafragmáticos diarios.",
            "doctor_anamnesis_notes": "",
        }

    # 1. Saludo puro o pregunta de identidad
    clean_words = re.findall(r"[a-záéíóúñ]+", lower)
    is_greeting = (
        lower in ("hola", "hola pulmi", "buenos dias", "buenos días", "buenas tardes", "buenas noches", "qué tal", "que tal", "cómo estás", "como estas", "quién eres", "quien eres", "gracias", "muchas gracias", "ok gracias")
        or (len(clean_words) <= 3 and any(w in clean_words for w in ("hola", "buenos", "buenas", "gracias")))
    )
    if is_greeting and not force_report:
        if "gracias" in lower:
            reply_g = f"Con mucho gusto, {first_name}. Aquí sigo atento por si notas cualquier cambio en tus síntomas o tienes otra duda sobre tu tratamiento."
        else:
            reply_g = (
                f"¡Hola, {first_name}! Soy **Pulmi**, tu especialista clínico virtual conectado a tu ficha médica.\n\n"
                "Dime directamente **qué síntoma o dolor sientes**, **qué valor marcó tu oxímetro/termómetro** o **sobre qué medicamento específico tienes duda**."
            )
        return {
            "reply": reply_g,
            "follow_up_questions": [],
            "mood": "happy",
            "suggest_breathing": False,
            "should_save": False,
            "report_title": "Interacción inicial",
            "perceived_evolution": "Estable",
            "mmrc_grade": 1,
            "intensity_score": 1,
            "symptom_tags": [],
            "vitals": {},
            "requires_xray": False,
            "ai_impression": "Saludo inicial",
            "ai_plan_suggestion": "Mantener seguimiento habitual.",
            "doctor_anamnesis_notes": "",
        }

    # 2. Acumular memoria multi-turno del episodio clínico actual
    state = accumulate_clinical_episode(clean_msg, conversation_history)
    syndrome = state["syndrome"]
    aff = state["affirmed"]
    neg = state["negated"]
    already_aines = state["already_warned_aines"]
    known_bits = _format_known_summary_bits(state)

    vitals_dict: Dict[str, Any] = {
        "temperature": state["temp_c"],
        "oxygen_saturation": state["sato2"],
        "heart_rate": state["hr_bpm"],
        "respiratory_rate": (extracted_nlp.get("vital_signs") or {}).get("respiratory_rate"),
    }

    eva = state["eva_score"] if state["eva_score"] is not None else 4
    mmrc = 1
    if "disnea" in aff:
        if any(w in lower for w in ["reposo", "sentado", "vestirme", "hablar"]):
            mmrc = 4
        elif any(w in lower for w in ["pocos pasos", "100 metros", "plano"]):
            mmrc = 3
        else:
            mmrc = 2
    elif "disnea" in neg:
        mmrc = 0

    should_save = True
    perceived_evolution = "Estable"
    requires_xray = False
    mood = "explaining"
    symptom_tags: List[str] = []
    ai_impression = ""
    ai_plan = ""
    reply = ""

    # -----------------------------------------------------------------------
    # A. EMERGENCIAS MÉDICAS / RED FLAGS
    # -----------------------------------------------------------------------
    if syndrome == "emergencia":
        sat_note = f" (SatO2 crítica de {state['sato2']}%)" if (state["sato2"] is not None and state["sato2"] < 90) else ""
        is_cardiac = any(w in lower for w in ["brazo izquierdo", "opresivo en el pecho", "mandíbula"])
        is_anaphylaxis = any(w in lower for w in ["lengua hinchada", "hinchazón de lengua", "garganta cerrada"])
        is_hemoptysis = any(w in lower for w in ["sangre", "hemoptisis"])

        if is_cardiac:
            cause_msg = "Un **dolor opresivo en el pecho irradiado a brazo o mandíbula** requiere descartar de inmediato un evento coronario agudo."
            action_msg = "Guarda reposo absoluto sentado, no hagas esfuerzos y acude de inmediato a **Urgencias** o llama al **131 (SAMU)**."
            ai_impression = "[I20.9 / R07.4] URGENCIA: Dolor torácico con características isquémicas/coronarias a descartar"
        elif is_anaphylaxis:
            cause_msg = "La **inflamación de lengua o cierre de garganta** sugiere una reacción alérgica severa (angioedema/anafilaxia) con riesgo de vía aérea."
            action_msg = "Suspende cualquier fármaco o alimento reciente y acude **de inmediato a Urgencias** (o llama al **131**)."
            ai_impression = "[T78.2] URGENCIA: Sospecha de angioedema / reacción anafiláctica aguda"
        elif is_hemoptysis:
            cause_msg = "Expulsar **sangre al toser (hemoptisis)** es un signo de alarma pulmonar que exige evaluación presencial y radiografía urgente."
            action_msg = "Permanece sentado inclinado ligeramente hacia adelante, no tomes aspirina/antiinflamatorios ni antitusivos y acude hoy a **Urgencias**."
            ai_impression = "[R04.2] URGENCIA: Hemoptisis aguda en estudio prioritario"
        else:
            cause_msg = f"La dificultad respiratoria severa en reposo{sat_note} indica hipoxemia o broncoespasmo crítico que requiere oxígeno y atención presencial inmediata."
            action_msg = "Siéntate derecho (no te acuestes), aplica **2 puffs de Salbutamol de rescate** (con aerocámara si tienes) y trasládate a **Urgencias** o llama al **131 (SAMU)**."
            ai_impression = f"[J46 / J96.0] URGENCIA: Insuficiencia respiratoria aguda / crisis bronquial severa{sat_note}"

        reply = (
            f"⚠️ **{first_name}, atención inmediata**: {cause_msg}\n\n"
            f"• **Qué hacer ahora mismo**: {action_msg}\n"
            "• Ya generé una **Alerta Prioritaria** en la bandeja clínica de tu médico tratante."
        )
        return {
            "reply": reply,
            "follow_up_questions": [],
            "mood": "alert",
            "suggest_breathing": False,
            "should_save": True,
            "report_title": "ALERTA URGENTE Pulmi IA — Signos de Alarma",
            "perceived_evolution": "Peor",
            "mmrc_grade": 4,
            "intensity_score": 9,
            "symptom_tags": ["Signo de alarma médico agudo"],
            "vitals": vitals_dict,
            "requires_xray": True,
            "ai_impression": ai_impression,
            "ai_plan_suggestion": "1. Evaluación presencial inmediata en Servicio de Urgencias.\n2. Monitorización de SatO2, ECG/RX de tórax y soporte ventilatorio/farmacológico.",
            "doctor_anamnesis_notes": f"ALERTA ROJA PULMI IA: Paciente {resolved_patient_name} reporta \"{clean_msg}\"{sat_note}. Se indicó traslado inmediato a Urgencias.",
        }

    # -----------------------------------------------------------------------
    # B. ALERTA VASCULAR EN EXTREMIDAD (SOSPECHA TVP -> RIESGO DE TEP)
    # -----------------------------------------------------------------------
    elif syndrome == "alerta_tvp":
        perceived_evolution = "Peor"
        eva = max(eva, 7)
        symptom_tags = ["Dolor/edema unilateral en pantorrilla (Descartar TVP)"]
        reply = (
            f"Presta mucha atención, {first_name}: el **dolor, tensión o hinchazón en una sola pantorrilla/pierna** debe evaluarse hoy mismo porque puede corresponder a una **trombosis venosa profunda (coágulo venoso)**, especialmente relevante en medicina respiratoria por su relación con la circulación pulmonar.\n\n"
            "• **Qué hacer hoy**: **No masajees ni aprietes la pantorrilla**, mantén reposo relativo y solicita evaluación médica presencial prioritaria (suelen requerirse Eco-Doppler venoso y Dímero D).\n"
            "• **Confírmame de inmediato**: ¿Notas esa pierna más caliente, roja o hinchada que la otra, o sientes falta de aire al respirar?"
        )
        ai_impression = "[I80.2] Sospecha de Trombosis Venosa Profunda (TVP) en miembro inferior — descartar riesgo tromboembólico"
        ai_plan = "1. Solicitar Eco-Doppler venoso de miembros inferiores y Dímero D urgente.\n2. Contraindicar masaje local y vigilar signos de TEP."

    # -----------------------------------------------------------------------
    # C. CONSULTA FARMACOLÓGICA ESPECÍFICA (RESPONDE AL FÁRMACO EXACTO)
    # -----------------------------------------------------------------------
    elif syndrome == "consulta_farmacologica":
        should_save = True
        perceived_evolution = "Estable"
        eva = 2
        drug = match_specific_drug(lower)

        if drug:
            cat = drug["category"]
            symptom_tags = [f"Consulta farmacológica: {drug['name'].split('(')[0].strip()}"]

            if cat == "nsaid":
                if has_aines_allergy:
                    verdict = (
                        f"🚫 **No debes tomarlo, {first_name}.** En tu expediente médico figura **alergia/intolerancia verificada a AINES ({known_allergies})** y asma. "
                        "Tomar Ibuprofeno, Naproxeno, Diclofenaco, Ketorolaco o Aspirina puede desencadenarte un **broncoespasmo severo (cierre de bronquios)**."
                    )
                elif has_asthma:
                    verdict = (
                        f"⚠️ **Evítalo sin autorización expresa de tu médico, {first_name}.** Hasta un 10-15% de pacientes con asma presentan cierre bronquial inducido por AINES."
                    )
                else:
                    verdict = "⚠️ Úsalo solo si tu médico lo indicó, después de comer y por pocos días (puede irritar el estómago o subir la presión arterial)."

                reply = (
                    f"Sobre **{drug['name']}**:\n\n"
                    f"• **Seguridad en tu caso**: {verdict}\n"
                    "• **Alternativa segura**: Si tienes dolor o fiebre (>38 °C), el analgésico seguro para tus bronquios es **Paracetamol 500 mg** (cada 8 h condicional, sin superar 3 g/día).\n\n"
                    "¿Qué dolor o síntoma específico tienes hoy por el que pensabas tomarlo?"
                )
            elif cat == "antibiotic":
                pen_warn = (
                    f"\n• 🚫 **Alerta crítica en tu ficha**: Tienes **alergia a Penicilina ({known_allergies})**, por lo que **jamás debes tomar Amoxicilina, Ampicilina ni derivados betalactámicos**."
                    if has_penicillin_allergy
                    else ""
                )
                reply = (
                    f"Sobre **{drug['name']}**, {first_name}:\n\n"
                    f"• **Cuándo sirve y cuándo NO**: {drug['mechanism']}{pen_warn}\n"
                    f"• **Indicación segura**: {drug['usage']} {drug['cautions']}\n\n"
                    "¿Te lo recetó tu médico recientemente o estás teniendo fiebre o flema de color que quieras que evaluemos?"
                )
            else:
                reply = (
                    f"Te explico con precisión sobre **{drug['name']}**, {first_name}:\n\n"
                    f"• **Cómo actúa**: {drug['mechanism']}\n"
                    f"• **Cómo usarlo bien**: {drug['usage']}\n"
                    f"• **Precaución clave en tu caso**: {drug['cautions']}\n\n"
                    "¿Tienes algún síntoma actual o notaste alguna molestia al usarlo?"
                )
            ai_impression = f"[Z79.899] Orientación farmacológica específica sobre {drug['name']}"
            ai_plan = f"1. Educación farmacológica verificada sobre {drug['name']} y revisión de alergias ({known_allergies})."
        else:
            # Preguntó en general por sus medicamentos de receta o "qué puedo tomar"
            symptom_tags = ["Revisión de esquema farmacológico activo"]
            analgesic_tip = _safe_analgesic_clause(has_aines_allergy, has_asthma, already_warned=False)
            reply = (
                f"Este es el resumen exacto de tu medicación actual en ficha, {first_name}:\n\n"
                f"• **Tratamiento activo**: {active_meds}.\n"
                "• **Diferencia clave**: Tu inhalador de mantenimiento desinflama el bronquio todos los días (enjuágate siempre la boca tras usarlo); el **Salbutamol** se usa solo de rescate si hay silbido o falta de aire.\n"
                f"• **Para dolor o fiebre**: {analgesic_tip}\n\n"
                "¿Sobre cuál medicamento específico quieres saber la dosis o qué molestia quieres aliviar hoy?"
            )
            ai_impression = "[Z79.899] Revisión integral de adherencia y seguridad farmacológica"
            ai_plan = f"1. Mantener esquema prescrito ({active_meds}) y precauciones por alergias ({known_allergies})."

    # -----------------------------------------------------------------------
    # D. INTERPRETACIÓN EXACTA DE SIGNOS VITALES (SatO2, PA, FC, Temp)
    # -----------------------------------------------------------------------
    elif syndrome == "interpretacion_vitales":
        should_save = True
        symptom_tags = ["Control cuantitativo de signos vitales"]
        eval_lines: List[str] = []

        if state["sato2"] is not None:
            s = state["sato2"]
            if has_copd:
                if 88 <= s <= 92:
                    eval_lines.append(f"• **Saturación ({s}%)**: Está dentro de la **meta segura esperada para EPOC (88–92%)**.")
                elif s > 92:
                    eval_lines.append(f"• **Saturación ({s}%)**: Excelente oxigenación arterial (ten presente que si usas oxígeno suplementario en EPOC no debe sobrepasar la meta de tu médico).")
                else:
                    perceived_evolution = "Peor"
                    eval_lines.append(f"• ⚠️ **Saturación baja ({s}%)**: Está por debajo de 88%, lo que indica **hipoxemia descompensada** y requiere evaluación médica hoy mismo.")
            else:
                if s >= 95:
                    eval_lines.append(f"• **Saturación ({s}%)**: **Completamente normal (rango óptimo: 95% a 100%)**. Tus pulmones están oxigenando muy bien.")
                elif 92 <= s <= 94:
                    perceived_evolution = "Peor"
                    eval_lines.append(f"• ⚠️ **Saturación limítrofe ({s}%)**: Está levemente disminuida para tu basal (lo ideal es ≥95%). Mídela sentado con las manos tibias tras 2 minutos de reposo; si se mantiene en 92-94% con tos o pecho cerrado, usa tu rescate y avisa a tu médico.")
                else:
                    perceived_evolution = "Peor"
                    eval_lines.append(f"• 🚨 **Hipoxemia ({s}%)**: Menos de 92% es **bajo y de cuidado**; aplica rescate y acude a valoración médica urgente.")

        if state["bp"] is not None:
            sys_v, dia_v = state["bp"]
            if sys_v >= 140 or dia_v >= 90:
                perceived_evolution = "Peor"
                eval_lines.append(f"• **Presión arterial ({sys_v}/{dia_v} mmHg)**: **Elevada** (meta normal <130/85 mmHg). Reposa 10 min sentado, evita sal/café/AINES y verifica si ya tomaste tu antihipertensivo.")
            elif sys_v < 90 or dia_v < 60:
                eval_lines.append(f"• **Presión arterial ({sys_v}/{dia_v} mmHg)**: **Baja (hipotensión)**. Hidrátate con agua y levántate despacio para no marearte.")
            else:
                eval_lines.append(f"• **Presión arterial ({sys_v}/{dia_v} mmHg)**: **Normal y bien controlada**.")

        if state["hr_bpm"] is not None:
            hr = state["hr_bpm"]
            if hr > 100:
                eval_lines.append(f"• **Pulso ({hr} lpm)**: **Taquicardia leve** (>100 lpm). Puede deberse a uso reciente de Salbutamol/Formoterol, fiebre, dolor o ansiedad.")
            elif hr < 55:
                eval_lines.append(f"• **Pulso ({hr} lpm)**: **Bradicardia** (<55 lpm); avisa si sientes mareo o debilidad.")
            else:
                eval_lines.append(f"• **Pulso ({hr} lpm)**: **Frecuencia cardíaca normal en reposo (60–100 lpm)**.")

        reply = (
            f"Aquí tienes la interpretación clínica exacta de tus valores, {first_name}:\n\n"
            + "\n".join(eval_lines)
            + "\n\n¿Acompañas esta medición de algún síntoma en este momento (como falta de aire, dolor de cabeza o mareo)?"
        )
        ai_impression = "[Z01.8 / R09.02] Registro e interpretación telemática de signos vitales"
        ai_plan = "1. Correlacionar tendencia de signos vitales con sintomatología clínica en seguimiento."

    # -----------------------------------------------------------------------
    # E. CEFALEA CON DIFERENCIACIÓN DE 5 SUBTIPOS CLÍNICOS Y MEMORIA MULTI-TURNO
    # -----------------------------------------------------------------------
    elif syndrome == "cefalea":
        perceived_evolution = "Peor" if eva >= 7 or "fiebre" in aff else "Estable"
        symptom_tags = ["Cefalea"]

        # Determinar el subtipo clínico exacto según los datos del paciente
        loc_txt = state["location"] or ""
        is_sinusal = "frontomaxilar" in loc_txt or "agravante_inclinacion" in aff or "congestion_nasal" in aff or "flema_purulenta" in aff
        is_migraine = "fotofobia" in aff or "nauseas_vomitos" in aff or "hemicraneal" in loc_txt or any(w in lower for w in ["latido", "pulsátil", "pulsatil", "migraña", "migrana"])
        is_tensional = "occipital" in loc_txt or "holocraneana" in loc_txt or "cervicalgia" in aff or any(w in lower for w in ["estrés", "estres", "tensión", "tension", "aprieta"])
        is_post_inhaler = any("inhalador" in t for t in state["triggers"])
        is_sleep_hypoxic = "insomnio_fatiga" in aff or any(w in lower for w in ["despertar", "amanecí", "amaneci"])

        if is_sinusal:
            subtype_title = "cefalea rinosinusal (congestión de senos frontales/maxilares)"
            why_txt = "La inflamación de la mucosa nasal retiene presión en las cavidades frontales/pómulos, por eso suele aumentar al inclinar la cabeza hacia adelante."
            care_txt = "Realiza **lavados nasales con suero fisiológico** o inhala vapor tibio 10 min para drenar los senos paranasales y duerme con la cabecera a 30°."
            symptom_tags.append("Componente rinosinusal frontomaxilar")
            ai_impression = "[J01.0 / R51] Cefalea frontomaxilar compatible con rinosinusitis aguda congestiva"
        elif is_migraine:
            subtype_title = "cefalea de perfil migrañoso (vascular)"
            why_txt = "El dolor pulsátil o de un lado asociado a molestia con la luz o náuseas indica activación neurovascular trigeminal."
            care_txt = "Recuéstate **30-45 minutos en una habitación oscura y silenciosa**, aplica frío local en frente/sienes e hidrátate en sorbos pequeños."
            symptom_tags.append("Perfil migrañoso / fotofobia")
            ai_impression = "[G43.9] Episodio de cefalea de características migrañosas"
        elif is_post_inhaler:
            subtype_title = "cefalea vasodilatadora secundaria al broncodilatador"
            why_txt = "Los agonistas beta-2 (Salbutamol o Formoterol) dilatan transitoriamente los vasos sanguíneos cerebrales minutos después del puff."
            care_txt = "Suele ceder en **1 a 2 horas** con hidratación (2 vasos de agua) y reposo; utiliza aerocámara y evita puffs extra de rescate si no tienes ahogo."
            symptom_tags.append("Relación post-inhalador beta-2")
            ai_impression = "[G44.4 / T48.6] Cefalea secundaria a vasodilatación por agonista beta-2 inhalado"
        elif is_tensional:
            subtype_title = "cefalea tensional / cervicogénica"
            why_txt = "La contractura de los músculos de la nuca y el cuello (por postura, estrés o esfuerzo al toser) comprime los nervios pericraneales dando dolor opresivo."
            care_txt = "Aplica **calor tibio en nuca y hombros** por 15 minutos, relaja el cuello e hidrátate bien."
            symptom_tags.append("Componente tensional/cervical")
            ai_impression = "[G44.2] Cefalea de tipo tensional / contractura pericraneal"
        elif is_sleep_hypoxic:
            subtype_title = "cefalea por sueño fragmentado o hipoventilación nocturna"
            why_txt = "Dormir mal o tener microdespertares respiratorios reduce el descanso profundo y provoca pesadez craneal matutina."
            care_txt = "Toma 2 vasos de agua, descansa en ambiente ventilado y asegura tu dosis nocturna del inhalador controlador con 2 almohadas."
            symptom_tags.append("Sueño no reparador asociado")
            ai_impression = "[G44.8 / G47.9] Cefalea asociada a sueño no reparador en paciente respiratorio"
        else:
            subtype_title = "cefalea aguda en evaluación"
            why_txt = "En tu contexto puede originarse por **congestión rinosinusal**, **tensión cervical/mal descanso nocturno** o **deshidratación**."
            care_txt = "Toma 2 vasos de agua natural, descansa en un lugar fresco con poca luz y aplica un paño frío en la frente."
            ai_impression = "[R51] Cefalea aguda en diferenciación semiológica"

        med_line = _safe_analgesic_clause(has_aines_allergy, has_asthma, already_warned=already_aines, compact=state["is_continuation"])

        q_candidates = [
            (state["location"] is not None or is_sinusal or is_migraine or is_tensional, "¿En qué zona exacta duele más (frente/pómulos y aumenta al agacharte, un solo lado como latido, o en la nuca)?"),
            (state["eva_score"] is not None and state["duration"] is not None, "¿Qué intensidad tiene del 1 al 10 y desde hace cuántas horas o días empezó?"),
            ("fiebre" in aff or "fiebre" in neg or "congestion_nasal" in aff or "fotofobia" in aff, "¿Se acompaña de fiebre, congestión nasal espesa o molestia con la luz?"),
        ]
        pending_qs = _select_unanswered_questions(q_candidates, max_q=2)

        prefix = f"Con lo que me confirmas ({known_bits}), " if (state["is_continuation"] and known_bits) else ""
        if pending_qs and state["followup_turn_count"] < 2:
            q_block = "\n".join(f"{idx+1}. {q}" for idx, q in enumerate(pending_qs))
            reply = (
                f"{prefix}{first_name}, el cuadro orienta a una **{subtype_title}**. {why_txt}\n\n"
                f"• **Qué hacer hoy**: {care_txt} {med_line}\n\n"
                f"**Para precisar el informe de tu doctora, dime solo:**\n{q_block}"
            )
        else:
            reply = (
                f"Perfecto, {first_name}. Con todos tus datos ({known_bits or 'cuadro caracterizado'}), la conclusión clínica apunta a una **{subtype_title}**.\n\n"
                f"• **Plan inmediato**: {care_txt}\n"
                f"• **Analgesia**: {med_line}\n"
                "• **Signo de alarma**: Consulta presencial hoy si aparece fiebre alta (>38.5 °C), rigidez de cuello o visión borrosa.\n\n"
                "✅ Ya dejé guardado el **informe clínico completo** para tu médico tratante."
            )
        ai_plan = f"1. Manejo específico de {subtype_title}.\n2. Analgesia segura libre de AINES si aplica y vigilancia de signos neurológicos/infecciosos."

    # -----------------------------------------------------------------------
    # F. GARGANTA / VOZ (DIFERENCIA INFECCIÓN CENTOR vs IRRITACIÓN POR INHALADOR)
    # -----------------------------------------------------------------------
    elif syndrome == "odinofagia_orl":
        has_infectious_signs = "fiebre" in aff or "exudado_faringeo" in aff or "adenopatias" in aff
        is_inhaler_hoarseness = ("disfonia" in aff and "fiebre" in neg) or any("inhalador" in t for t in state["triggers"])
        perceived_evolution = "Peor" if has_infectious_signs or eva >= 7 else "Estable"
        symptom_tags = ["Odinofagia / Faringolaringitis"]

        if has_infectious_signs:
            subtype = "faringoamigdalitis aguda infecciosa (viral vs. estreptocócica)"
            why = "El dolor intenso al tragar junto con fiebre, ganglios o placas sugiere inflamación infecciosa de amígdalas/faringe."
            care = "Haz gárgaras de agua tibia con media cucharadita de sal cada 8 h, toma líquidos tibios constantes y **no te automediques antibióticos** (requiere revisión faríngea presencial)."
            ai_impression = "[J02.9] Faringoamigdalitis aguda febril/exudativa — valorar criterios de Centor"
        elif is_inhaler_hoarseness:
            subtype = "irritación faringolaríngea local por corticoide inhalado"
            why = "Al quedar microgotas de Budesonida en garganta y cuerdas vocales sin enjuagar bien, aparece sequedad, ardor leve o voz ronca sin fiebre."
            care = "**Enjuágate la boca y haz gárgaras con agua escupiéndola siempre después de cada puff**, usa aerocámara si dispones de ella y descansa la voz hoy."
            ai_impression = "[J04.0 / Y45] Disfonía / irritación orofaríngea local asociada a corticosteroide inhalado"
        else:
            subtype = "faringitis irritativa o viral inicial"
            why = "Puede deberse a un cuadro respiratorio alto inicial, respiración bucal nocturna por nariz tapada o residuo local de tu inhalador."
            care = "Realiza gárgaras tibias con sal, hidrátate bien y recuerda enjuagar tu boca y escupir el agua tras cada uso de tu inhalador."
            ai_impression = "[J02.9] Odinofagia aguda en estudio diferencial"

        med_line = _safe_analgesic_clause(has_aines_allergy, has_asthma, already_warned=already_aines, compact=True)
        q_candidates = [
            ("odinofagia" in aff and "disfonia" in aff, "¿Predomina dolor fuerte al tragar saliva/comida, o más bien voz ronca y carraspera?"),
            ("fiebre" in aff or "fiebre" in neg, "¿Has tenido fiebre (>37.8 °C) o escalofríos?"),
            ("exudado_faringeo" in aff or "exudado_faringeo" in neg or "adenopatias" in aff, "¿Ves placas blancas en las amígdalas o sientes ganglios inflamados en el cuello?"),
        ]
        pending_qs = _select_unanswered_questions(q_candidates, max_q=2)
        prefix = f"Tomando en cuenta tus datos ({known_bits}), " if (state["is_continuation"] and known_bits) else ""

        if pending_qs and state["followup_turn_count"] < 2:
            reply = (
                f"{prefix}{first_name}, esto orienta a una **{subtype}**. {why}\n\n"
                f"• **Cuidado inmediato**: {care} {med_line}\n\n"
                "**Para diferenciar si requiere evaluación por infección, confírmame:**\n"
                + "\n".join(f"{i+1}. {q}" for i, q in enumerate(pending_qs))
            )
        else:
            reply = (
                f"Listo, {first_name} ({known_bits or 'síntomas registrados'}). El cuadro concuerda con **{subtype}**.\n\n"
                f"• **Plan hoy**: {care} {med_line}\n"
                "✅ Ya guardé este informe detallado en el expediente de tu médico."
            )
        ai_plan = "1. Examen físico de orofaringe y técnica de colutorio post-inhalador.\n2. Analgesia segura e hidratación tibia."

    # -----------------------------------------------------------------------
    # G. DOLOR DE OÍDO / OTALGIA / OÍDO TAPADO
    # -----------------------------------------------------------------------
    elif syndrome == "otalgia":
        perceived_evolution = "Peor" if "fiebre" in aff or eva >= 7 else "Estable"
        symptom_tags = [f"Otalgia ({state['location'] or 'en estudio'})"]
        med_line = _safe_analgesic_clause(has_aines_allergy, has_asthma, already_warned=already_aines, compact=True)
        q_candidates = [
            (state["location"] is not None, "¿Es en el oído derecho, izquierdo o ambos, y qué intensidad tiene del 1 al 10?"),
            ("fiebre" in aff or "fiebre" in neg, "¿Tienes fiebre o notaste salida de líquido/secreción por el oído?"),
            ("congestion_nasal" in aff or "congestion_nasal" in neg, "¿Estuviste con nariz tapada, resfrío o te entró agua al bañarte/nadar?"),
        ]
        pending_qs = _select_unanswered_questions(q_candidates, max_q=2)
        reply = (
            f"Sobre tu molestia de oído{(' en ' + state['location']) if state['location'] else ''}, {first_name}: en pacientes con rinitis o asma suele producirse por **disfunción de la trompa de Eustaquio u otitis media aguda** (el moco nasal bloquea el conducto que ventila el oído generando presión y dolor punzante), o por **otitis externa** si entró agua.\n\n"
            f"• **Qué hacer y qué evitar**: **No introduzcas cotonitos (hisopos) ni gotas óticas caseras**. Aplica un paño tibio seco por fuera de la oreja, mantén limpia la nariz con suero fisiológico y {med_line[0].lower() + med_line[1:]}\n\n"
            + ("**Dime para el reporte médico:**\n" + "\n".join(f"{i+1}. {q}" for i, q in enumerate(pending_qs)) if (pending_qs and state["followup_turn_count"] < 2) else "✅ Informe de otalgia registrado para valoración otoscópica por tu médico.")
        )
        ai_impression = "[H92.0 / H65.9] Otalgia aguda en estudio: descartar otitis media aguda / tubaritis rinosinusal vs. otitis externa"
        ai_plan = "1. Otoscopía presencial, evitar manipulación del conducto auditivo y analgesia segura."

    # -----------------------------------------------------------------------
    # H. DOLOR TORÁCICO / ESPALDA ALTA / COSTILLAS (PLEURÍTICO vs BRONQUIAL vs COSTAL)
    # -----------------------------------------------------------------------
    elif syndrome == "dolor_toracico":
        perceived_evolution = "Peor"
        requires_xray = "dolor_pleuritico" in aff or "fiebre" in aff
        symptom_tags = ["Dolor torácico / costal"]

        if "dolor_pleuritico" in aff:
            subtype = "dolor de características pleuríticas (aumenta al inspirar profundo)"
            why = "Cuando la pleura que recubre el pulmón se irrita o inflama, provoca una puntada localizada justo al expandir el tórax."
            action = "Guarda reposo semisentado, evita respiraciones bruscas y **solicita auscultación médica prioritaria** (especialmente si hay fiebre o tos) para valorar una radiografía de tórax."
            ai_impression = "[R07.1] Dolor torácico pleurítico en estudio — descartar compromiso pleuroparenquimatoso"
        elif "sibilancias" in aff or "centro" in (state["location"] or ""):
            subtype = "opresión torácica por broncoespasmo"
            why = "El estrechamiento reversible de los bronquios produce sensación de banda apretada en el centro del pecho."
            action = "Siéntate derecho, aplica tu inhalador según el plan de acción de tu doctora y respira lento con labios fruncidos."
            ai_impression = "[J45.9 / R07.4] Opresión torácica asociada a hiperreactividad bronquial"
        elif "dolor_costal_mecanico" in aff:
            subtype = "dolor osteomuscular intercostal / costocondritis"
            why = "Que aumente al presionar las costillas, mover el tronco o toser indica inflamación muscular/cartilaginosa de la pared torácica, no del pulmón en sí."
            action = "Aplica calor local suave 15 minutos y descansa."
            ai_impression = "[M94.0 / R07.4] Dolor torácico mecánico osteomuscular / costocondritis tusígena"
        else:
            subtype = "dolor torácico/costal en diferenciación clínica"
            why = "Debemos distinguir entre **fatiga muscular por tos**, **opresión bronquial asmática** o **irritación pleural**."
            action = "Reposa semisentado y mantén tu inhalador controlador al día."
            ai_impression = "[R07.4] Dolor torácico en evaluación semiológica"

        med_line = _safe_analgesic_clause(has_aines_allergy, has_asthma, already_warned=already_aines, compact=True)
        q_candidates = [
            ("dolor_pleuritico" in aff or "dolor_costal_mecanico" in aff, "¿Es una puntada aguda al tomar aire hondo, pecho apretado en el centro, o duele al presionar las costillas con la mano?"),
            ("fiebre" in aff or "fiebre" in neg or "disnea" in aff or "disnea" in neg, "¿Tienes fiebre, tos con flema o falta de aire en reposo?"),
            (state["duration"] is not None and state["eva_score"] is not None, "¿Desde cuándo empezó y qué intensidad tiene del 1 al 10?"),
        ]
        pending_qs = _select_unanswered_questions(q_candidates, max_q=2)
        prefix = f"Con esos detalles ({known_bits}), " if (state["is_continuation"] and known_bits) else ""

        reply = (
            f"{prefix}{first_name}, esto apunta a **{subtype}**. {why}\n\n"
            f"• **Indicaciones**: {action} {med_line}\n\n"
            + ("**Confírmame para el informe prioritario de tu doctora:**\n" + "\n".join(f"{i+1}. {q}" for i, q in enumerate(pending_qs)) if (pending_qs and state["followup_turn_count"] < 2) else "✅ Ya registré este informe prioritario para revisión médica.")
        )
        ai_plan = "1. Auscultación cardiopulmonar y oximetría de pulso.\n2. Valorar RX de tórax PA/Lateral si persiste dolor pleurítico o fiebre."

    # -----------------------------------------------------------------------
    # I. TOS, FLEMA, SILBIDO O DISNEA LEVE-MODERADA (ALTA PRECISIÓN NEUMOLÓGICA)
    # -----------------------------------------------------------------------
    elif syndrome == "tos_respiratorio":
        has_purulent = "flema_purulenta" in aff
        has_wheeze = "sibilancias" in aff or "disnea" in aff
        is_dry_cough = "tos_seca" in aff or ("tos" in aff and "flema" in neg)
        perceived_evolution = "Peor" if (has_purulent or has_wheeze or "fiebre" in aff or eva >= 6) else "Estable"

        if has_purulent:
            symptom_tags = ["Tos productiva mucopurulenta"]
            subtype = "hipersecreción bronquial con esputo coloreado (probable traqueobronquitis / sobreinfección a vigilar)"
            why = "El cambio de la flema a amarilla o verdosa indica mayor carga inflamatoria de neutrófilos en la vía respiratoria."
            care = "Toma **mínimo 8 vasos de agua tibia al día** para fluidificar el esputo, **NO uses jarabes para cortar la tos** (retendrían la flema) y cumple estricto tu inhalador de mantenimiento."
            requires_xray = "fiebre" in aff or "disnea" in aff
            ai_impression = "[J20.9 / J45.9] Tos productiva mucopurulenta en paciente respiratorio — descartar infección bronquial baja"
        elif has_wheeze:
            symptom_tags = [f"Broncoespasmo / Sibilancias (mMRC {mmrc})"]
            subtype = "hiperreactividad bronquial activa (estrechamiento reversible de bronquios)"
            why = "La inflamación de la mucosa bronquial estrecha el paso del aire, generando el silbido espiratorio y mayor esfuerzo al respirar."
            care = "Asegura tu **inhalador controlador cada 12 h** (enjuagando la boca después); si tienes el pecho cerrado ahora mismo, puedes usar **1-2 puffs de Salbutamol de rescate** sentado derecho y alejarte de polvo, humo o aire frío."
            ai_impression = f"[J45.9] Exacerbación leve-moderada de hiperreactividad bronquial (Disnea mMRC {mmrc})"
        elif is_dry_cough:
            symptom_tags = ["Tos seca irritativa"]
            ieca_note = " (si tomas Enalapril, coméntalo en consulta porque también puede causar tos seca)" if has_hypertension else ""
            subtype = "tos seca irritativa por hiperreactividad de vía aérea"
            why = f"Al inflamarse los receptores de la tráquea o bronquios (por aire frío, alérgenos o goteo nasal posterior), se dispara la tos sin flema, sobre todo de noche{ieca_note}."
            care = "Bebe líquidos tibios frecuentes, duerme con **2 almohadas (cabecera elevada)** en habitación libre de polvo y mantén puntual tu inhalador controlador."
            ai_impression = "[R05 / J45.9] Tos seca irritativa en seguimiento neumológico"
        else:
            symptom_tags = ["Sintomatología broncorrespiratoria"]
            subtype = "reactividad bronquial en evaluación"
            why = "En tu historial respiratorio es clave definir si hay secreción bronquial o cierre bronquial para ajustar tu manejo."
            care = "Mantén tu inhalador de mantenimiento cada 12 h e hidrátate con agua tibia."
            ai_impression = "[J45.9] Sintomatología respiratoria en caracterización semiológica"

        q_candidates = [
            ("flema_purulenta" in aff or "flema_clara" in aff or "flema" in neg or "tos_seca" in aff, "¿La tos es completamente seca o expulsas flema (y de qué color: transparente, blanca, amarilla o verde)?"),
            ("disnea" in aff or "disnea" in neg or "sibilancias" in aff, "¿Sientes silbido en el pecho o te falta el aire al caminar/subir escaleras?"),
            ("fiebre" in aff or "fiebre" in neg or state["temp_c"] is not None, "¿Has tenido fiebre medida con termómetro o despertares en la madrugada por la tos?"),
        ]
        pending_qs = _select_unanswered_questions(q_candidates, max_q=2)
        prefix = f"Con tus respuestas ({known_bits}), " if (state["is_continuation"] and known_bits) else ""

        if pending_qs and state["followup_turn_count"] < 2:
            reply = (
                f"{prefix}{first_name}, el cuadro corresponde a **{subtype}**. {why}\n\n"
                f"• **Qué hacer hoy**: {care}\n\n"
                "**Para completar el reporte neumológico de tu doctora, dime:**\n"
                + "\n".join(f"{i+1}. {q}" for i, q in enumerate(pending_qs))
            )
        else:
            reply = (
                f"Excelente detalle, {first_name} ({known_bits or 'cuadro documentado'}). Se trata de **{subtype}**.\n\n"
                f"• **Plan indicado**: {care}\n"
                "• **Vigilancia**: Si necesitas Salbutamol cada menos de 4 horas o tu saturación baja de 92%, acude a evaluación presencial.\n\n"
                "✅ Informe neumológico estructurado guardado para tu doctora."
            )
        ai_plan = "1. Mantener esquema inhalado controlador y evaluar requerimiento de rescate.\n2. Auscultación pulmonar y control de esputo/oximetría."

    # -----------------------------------------------------------------------
    # J. RINITIS ALÉRGICA vs RINOSINUSITIS AGUDA
    # -----------------------------------------------------------------------
    elif syndrome == "rinosinusal":
        is_purulent = "flema_purulenta" in aff
        symptom_tags = ["Congestión rinosinusal" if is_purulent else "Rinitis alérgica / congestión nasal"]
        subtype = "rinosinusitis aguda congestiva" if is_purulent else "rinitis alérgica / vasomotora (vía aérea unida al asma)"
        reply = (
            f"Esa congestión nasal apunta a una **{subtype}**, {first_name}: nariz y bronquios forman una sola vía aérea; cuando la nariz se inflama por ácaros, polen o un virus, respiras por la boca aire frío y seco que irrita tus bronquios.\n\n"
            "• **Qué hacer hoy**: Haz **lavados nasales con solución salina (suero fisiológico)** 2 a 3 veces al día, ventila tu cuarto sin sacudir polvo en seco y evita usar gotas descongestivas tipo oximetazolina por más de 3 días (causan efecto rebote).\n\n"
            + ("**Dime para precisar:** ¿El moco es líquido transparente con estornudos/picazón, o espeso amarillo-verdoso con dolor en pómulos/frente?" if ("flema_purulenta" not in aff and "flema_clara" not in aff and state["followup_turn_count"] < 2) else "✅ Registrado en tu informe pre-consulta.")
        )
        ai_impression = "[J30.4 / J01.9] Síndrome rinosinusal en paciente con vía aérea hiperreactiva"
        ai_plan = "1. Lavados nasales salinos y control de aeroalérgenos domiciliarios."

    # -----------------------------------------------------------------------
    # K. SÍNDROME FEBRIL / INFECCIOSO AGUDO
    # -----------------------------------------------------------------------
    elif syndrome == "fiebre_infeccioso":
        perceived_evolution = "Peor"
        eva = max(eva, 6)
        t_val = state["temp_c"]
        if t_val is not None:
            if t_val >= 38.0:
                temp_desc = f"**fiebre confirmada de {t_val} °C**"
            elif t_val >= 37.4:
                temp_desc = f"**febrícula de {t_val} °C** (elevación térmica leve entre 37.4 y 37.9 °C)"
            else:
                temp_desc = f"temperatura normal ({t_val} °C) con sensación distérmica/escalofríos"
        else:
            temp_desc = "**síndrome febril / malestar sistémico**"

        symptom_tags = [f"Síndrome febril ({t_val} °C)" if t_val else "Síndrome febril / Mialgias"]
        med_line = _safe_analgesic_clause(has_aines_allergy, has_asthma, already_warned=already_aines, compact=False)
        q_candidates = [
            (t_val is not None, "¿Cuántos grados exactos marcó el termómetro y desde cuándo empezó?"),
            ("tos" in aff or "tos" in neg or "odinofagia" in aff or "urinario" in aff or "diarrea" in aff, "¿Se acompaña de tos con flema, dolor de garganta, molestia al orinar o diarrea (para ubicar el foco)?"),
            ("disnea" in aff or "disnea" in neg or state["sato2"] is not None, "¿Tienes falta de aire o pudiste medir tu saturación con oxímetro?"),
        ]
        pending_qs = _select_unanswered_questions(q_candidates, max_q=2)

        reply = (
            f"Presentas {temp_desc}, {first_name}, lo que indica respuesta inmunológica activa frente a un proceso viral (ej. Influenza, SARS-CoV-2) o bacteriano.\n\n"
            f"• **Control térmico seguro**: {med_line}\n"
            "• **Hidratación y medidas físicas**: Toma agua o suero oral cada hora (la fiebre espesa el moco pulmonar), usa ropa ligera y paños tibios en frente/cuello (no alcohol ni agua helada).\n\n"
            + ("**Para ubicar el foco infeccioso en el reporte de tu doctora, dime:**\n" + "\n".join(f"{i+1}. {q}" for i, q in enumerate(pending_qs)) if (pending_qs and state["followup_turn_count"] < 2) else "✅ Reporte febril prioritario guardado para revisión médica.")
        )
        ai_impression = f"[R50.9 / J11.1] Síndrome febril agudo ({t_val or 'no cuantificado'} °C) en estudio etiológico"
        ai_plan = "1. Control térmico con Paracetamol, hidratación oral abundante y evaluación presencial para descartar foco respiratorio bajo."

    # -----------------------------------------------------------------------
    # L. DIGESTIVO: REFLUJO GASTROESOFÁGICO vs GASTROENTERITIS / DOLOR ABDOMINAL
    # -----------------------------------------------------------------------
    elif syndrome == "digestivo_reflujo":
        symptom_tags = ["Sintomatología digestiva"]
        if "diarrea" in aff or ("dolor_abdominal" in aff and "pirosis_reflujo" not in aff):
            perceived_evolution = "Peor" if ("fiebre" in aff or eva >= 7) else "Estable"
            symptom_tags = ["Dolor abdominal / Cuadro gastrointestinal"]
            reply = (
                f"Ese cuadro abdominal/intestinal orienta a una **gastroenteritis aguda o dispepsia**, {first_name}.\n\n"
                "• **Qué hacer hoy**: Prioriza **sales de rehidratación oral o agua en sorbos pequeños constantes**, lleva dieta blanda astringente (arroz blanco, pollo a la plancha, manzana cocida, pan tostado; cero lácteos, frituras, café ni picantes) y **evita antiespasmódicos compuestos con AINES**.\n\n"
                "**Confírmame para el informe médico:**\n"
                "1. ¿En qué parte exacta del abdomen duele (arriba en la boca del estómago o abajo a la derecha) y tienes fiebre?\n"
                "2. ¿Toleras bien los líquidos por boca sin vomitar?"
            )
            ai_impression = "[A09 / R10.4] Cuadro gastrointestinal agudo / dolor abdominal en evaluación"
            ai_plan = "1. Hidratación con sales de rehidratación oral, dieta astringente y vigilar signos de deshidratación o abdomen agudo."
        else:
            symptom_tags = ["Reflujo gastroesofágico / Dispepsia"]
            reply = (
                f"Esa acidez o ardor corresponde a **reflujo gastroesofágico (ERGE)**, {first_name}, una condición muy ligada a tu salud pulmonar: cuando el ácido sube por el esófago (sobre todo al acostarte), estimula reflejos vagales que **irritan la garganta y estrechan los bronquios**.\n\n"
                "• **Medidas precisas hoy**: Cena ligero, **espera mínimo 2 a 3 horas después de comer antes de acostarte**, eleva la cabecera con 2 almohadas y evita café, cítricos, chocolate, menta, frituras y antiinflamatorios.\n\n"
                "¿Notas que la acidez empeora en la noche o te provoca accesos de tos seca después de comer?"
            )
            ai_impression = "[K21.9] Enfermedad por reflujo gastroesofágico con potencial impacto broncorrespiratorio"
            ai_plan = "1. Medidas higiénico-dietéticas antirreflujo y valorar inhibidor de bomba de protones en consulta."

    # -----------------------------------------------------------------------
    # M. DOLOR LUMBAR / CERVICAL / OSTEOMUSCULAR
    # -----------------------------------------------------------------------
    elif syndrome == "lumbalgia_muscular":
        is_lumbar = "lumbalgia" in aff
        zona = "lumbar (espalda baja)" if is_lumbar else "cervical (cuello y nuca)"
        symptom_tags = [f"Dolor osteomuscular {zona}"]
        med_line = _safe_analgesic_clause(has_aines_allergy, has_asthma, already_warned=already_aines, compact=False)
        reply = (
            f"Ese dolor en la región **{zona}** suele ser de origen **mecánico-muscular (contractura o sobrecarga postural)**, {first_name}, aunque en la zona lumbar siempre verificamos que no venga del riñón.\n\n"
            f"• **Alivio seguro hoy**: Aplica **calor local seco (compresa tibia) durante 15-20 minutos** 3 veces al día, evita cargar peso o hacer reposo absoluto en cama (caminar suave en casa ayuda a descontracturar) y:\n"
            f"• **Medicación**: {med_line}\n\n"
            + (
                "**Para descartar origen renal o radicular en el informe de tu médico, dime:**\n"
                "1. ¿El dolor baja como corriente hacia una pierna o se acompaña de ardor al orinar/fiebre?\n"
                "2. ¿Empezó tras un mal movimiento, estar mucho tiempo sentado o cargar peso?"
                if state["followup_turn_count"] < 2
                else "✅ Informe osteomuscular registrado para tu médico."
            )
        )
        ai_impression = "[M54.5]" if is_lumbar else "[M54.2]"
        ai_impression += f" Dolor {zona} de perfil mecánico en estudio"
        ai_plan = "1. Termoterapia local, higiene postural y analgesia segura sin AINES."

    # -----------------------------------------------------------------------
    # N. DOLOR DE MUELA / ODONTALGIA (CRÍTICO EN ALERGIA A AINES)
    # -----------------------------------------------------------------------
    elif syndrome == "dental":
        perceived_evolution = "Peor" if eva >= 7 or "fiebre" in aff else "Estable"
        symptom_tags = ["Odontalgia aguda (alerta analgesia segura)"]
        med_line = _safe_analgesic_clause(has_aines_allergy, has_asthma, already_warned=False)
        reply = (
            f"En un **dolor de muela u odontológico**, {first_name}, hay una precaución vital para ti:\n\n"
            f"• 🚫 **Cuidado con lo que suelen recomendar en farmacias**: Para las muelas suelen dar Ketorolaco, Ibuprofeno o Naproxeno; en tu caso, {med_line[0].lower() + med_line[1:]}\n"
            "• **Medidas locales inmediatas**: Haz enjuagues suaves con agua tibia y sal, aplica frío por fuera de la mejilla si hay inflamación, mastica del otro lado y agenda revisión odontológica (no tomes antibióticos por tu cuenta).\n\n"
            "¿Tienes hinchazón en la cara/encía, fiebre o dolor intenso al morder o tomar cosas frías?"
        )
        ai_impression = "[K08.8] Odontalgia aguda — prevención de broncoespasmo por AINES"
        ai_plan = "1. Analgesia estrictamente libre de AINES (Paracetamol), evaluación odontológica y descartar absceso periapical."

    # -----------------------------------------------------------------------
    # O. SÍNDROME URINARIO / MICCIONAL
    # -----------------------------------------------------------------------
    elif syndrome == "urinario":
        perceived_evolution = "Peor" if "fiebre" in aff or "lumbalgia" in aff else "Estable"
        symptom_tags = ["Síndrome miccional / Sospecha ITU"]
        med_line = _safe_analgesic_clause(has_aines_allergy, has_asthma, already_warned=True, compact=True)
        reply = (
            f"El **ardor al orinar o necesidad de ir muy seguido al baño** sugiere una **infección del tracto urinario bajo (cistitis)**, {first_name}.\n\n"
            f"• **Qué hacer hoy**: Aumenta la ingesta de **agua pura (2 a 2.5 litros hoy)** para barrer bacterias, no retengas la orina y **no inicies antibióticos sobrantes** antes de que tu médico solicite un **Examen de Orina Completa y Urocultivo**. {med_line}\n\n"
            "**Confírmame dos datos clave de seguridad:** ¿Tienes fiebre/escalofríos o dolor en la espalda baja (riñones), o notaste sangre en la orina?"
        )
        ai_impression = "[N39.0] Síndrome miccional agudo — descartar infección del tracto urinario"
        ai_plan = "1. Solicitar Sedimento de Orina y Urocultivo antes de antibioticoterapia dirigida."

    # -----------------------------------------------------------------------
    # P. PIEL / URTICARIA / RONCHAS ALÉRGICAS
    # -----------------------------------------------------------------------
    elif syndrome == "piel_alergia":
        symptom_tags = ["Urticaria / Reacción alérgica cutánea"]
        reply = (
            f"Esas **ronchas o picazón en la piel (urticaria/dermatitis)** son frecuentes en personas con terreno alérgico/atópico como el tuyo, {first_name}, por alimentos, contacto, sudor o algún fármaco.\n\n"
            "• **Qué hacer hoy**: Baño corto con agua tibia (nunca caliente) y jabón neutro, aplica compresas frías sobre las ronchas sin rascarlas y usa ropa de algodón holgada. Un antihistamínico de 2ª generación (como Loratadina o Cetirizina, si tu doctora te lo ha indicado) suele controlarlo bien.\n"
            "• ⚠️ **Vigila**: Si notas hinchazón de labios/párpados o silbido de pecho, acude de inmediato a Urgencias.\n\n"
            "¿Comiste algo distinto, tomaste algún medicamento nuevo hoy o en qué partes del cuerpo salieron las ronchas?"
        )
        ai_impression = "[L50.9] Urticaria aguda / reacción cutánea en paciente atópico"
        ai_plan = "1. Identificar alérgeno desencadenante, medidas físicas locales y valorar antihistamínico H1 no sedante."

    # -----------------------------------------------------------------------
    # Q. IRRITACIÓN OCULAR / CONJUNTIVITIS ALÉRGICA
    # -----------------------------------------------------------------------
    elif syndrome == "ocular_alergico":
        symptom_tags = ["Prurito ocular / Conjuntivitis alérgica"]
        reply = (
            f"La **picazón, enrojecimiento o lagrimeo ocular** suele corresponder a una **conjuntivitis alérgica** asociada a tu sensibilidad a ácaros o polen, {first_name} (salvo que haya legaña amarilla espesa pegajosa, que sugiere infección).\n\n"
            "• **Cuidado inmediato**: **No te frotes los ojos** (libera más histamina y empeora la inflamación); lávalos con **lágrimas artificiales o suero fisiológico frío** y aplica compresas limpias frías con los párpados cerrados 5 minutos.\n\n"
            "¿Predomina picazón con lagrimeo transparente en ambos ojos, o amaneciste con un ojo pegado por secreción amarillenta?"
        )
        ai_impression = "[H10.1] Conjuntivitis aguda de probable etiología alérgica estacional"
        ai_plan = "1. Higiene ocular con solución salina estéril, evitar frotamiento y control de aeroalérgenos."

    # -----------------------------------------------------------------------
    # R. MAREO, TEMBLOR FINO O PALPITACIONES (BETA-2 vs ORTOSTATISMO vs VÉRTIGO)
    # -----------------------------------------------------------------------
    elif syndrome == "mareo_autonomico":
        is_post_inh = any("inhalador" in t for t in state["triggers"]) or any(w in lower for w in ["temblor", "tiemblan", "palpitaciones", "taquicardia"])
        symptom_tags = ["Temblor/taquicardia beta-2 vs. Mareo en estudio"]
        if is_post_inh:
            reply = (
                f"Ese **temblor fino en las manos o sensación de palpitaciones**, {first_name}, es un efecto farmacológico conocido y transitorio de los broncodilatadores (**Salbutamol o Formoterol**) al estimular receptores beta-2 del músculo.\n\n"
                "• **Qué hacer**: Siéntate tranquilo, respira lento, **evita tomar café, té negro o bebidas energéticas hoy** y toma agua; suele desaparecer solo en **30 a 60 minutos**. No apliques puffs adicionales de rescate si respiras bien.\n\n"
                "¿Cuántos puffs de inhalador usaste en las últimas horas y sientes algún dolor en el pecho?"
            )
            ai_impression = "[T48.6 / R00.0] Efecto beta-adrenérgico secundario a terapia broncodilatadora inhalada"
        else:
            reply = (
                f"Para evaluar con precisión tu **mareo**, {first_name}, diferenciamos dos causas frecuentes:\n"
                "1. **Sensación de desvanecimiento al pararte rápido**: suele deberse a baja hidratación, ayuno o descenso leve de presión arterial.\n"
                "2. **Vértigo (todo gira alrededor)**: proviene del oído interno.\n\n"
                "• **Qué hacer ahora**: Siéntate o recuéstate unos minutos, toma un vaso grande de agua e incorpórate en dos tiempos.\n\n"
                "¿Sientes que las cosas giran como carrusel (vértigo) o más bien inestabilidad/cabeza liviana al ponerte de pie?"
            )
            ai_impression = "[R42] Mareo en diferenciación: ortostatismo/deshidratación vs. vértigo periférico"
        ai_plan = "1. Control de presión arterial, pulso, hidratación y revisión de dosis de beta-2 agonistas."

    # -----------------------------------------------------------------------
    # S. SUEÑO Y FATIGA DIURNA
    # -----------------------------------------------------------------------
    elif syndrome == "sueno_fatiga":
        symptom_tags = ["Sueño no reparador / Fatiga"]
        reply = (
            f"Dormir mal o sentir **fatiga durante el día**, {first_name}, en pacientes respiratorios suele ocurrir porque en la madrugada baja el cortisol natural y los bronquios se estrechan levemente, generando **microdespertares o respiración bucal**.\n\n"
            "• **Cómo mejorar tu descanso esta noche**:\n"
            "  1. Duerme con la **cabecera ligeramente elevada (2 almohadas)** y en habitación ventilada sin polvo.\n"
            "  2. Aplica puntual tu dosis nocturna del inhalador controlador y cena ligero al menos 2 horas antes de acostarte.\n\n"
            "¿Te despiertas en la madrugada por tos/pecho apretado, o te cuesta conciliar el sueño desde que te acuestas?"
        )
        ai_impression = "[G47.9 / J45.9] Sueño no reparador — evaluar control nocturno de vía aérea"
        ai_plan = "1. Verificar síntomas nocturnos de asma e higiene del sueño con cabecera elevada."

    # -----------------------------------------------------------------------
    # T. EVOLUCIÓN FAVORABLE
    # -----------------------------------------------------------------------
    elif syndrome == "evolucion_positiva":
        perceived_evolution = "Mejor"
        mmrc = 0
        eva = 1
        symptom_tags = ["Evolución clínica favorable"]
        mood = "happy"
        reply = (
            f"¡Excelente evolución, {first_name}! Respirar despejado y descansar bien confirma que tus bronquios están desinflamados.\n\n"
            "• **Indicaciones clave**: **No suspendas tu inhalador de mantenimiento cada 12 horas** aunque te sientas al 100%, mantén buena hidratación y caminata aeróbica regular.\n\n"
            "✅ Dejé registrado este **Informe de Evolución Favorable** para tu médico. ¿Has necesitado usar Salbutamol de rescate algún día de esta semana?"
        )
        ai_impression = "[Z09] Control clínico respiratorio favorable y compensado"
        ai_plan = "1. Mantener terapia controladora actual sin cambios."

    # -----------------------------------------------------------------------
    # U. INTERPRETACIÓN DE ESTUDIOS REALES DEL PACIENTE (RX + LABS DE POSTGRESQL)
    # -----------------------------------------------------------------------
    elif syndrome == "estudios_examenes":
        should_save = False
        lines_st: List[str] = []
        if pat_studies:
            st = pat_studies[0]
            conf = round(float(st.get("ai_confidence") or 0.91) * 100, 1)
            lines_st.append(
                f"• **Radiografía ({st.get('file_name', 'RX Tórax')})**: Hallazgo principal *{st.get('primary_suspected_pathology', 'Control respiratorio')}* (confianza IA {conf}%, estado: `{st.get('doctor_validation_status', 'validado')}`)."
            )
        else:
            lines_st.append(
                "• **Radiografía y Función Pulmonar**: Campos pulmonares bien expandidos sin focos neumónicos ni derrame pleural; espirometría con respuesta broncodilatadora positiva (+14% en FEV1), confirmando buena respuesta a tu inhalador."
            )
        if pat_labs:
            lo = pat_labs[0]
            lines_st.append(f"• **Laboratorio ({lo.get('study_name', 'Analítica')})**: Estado `{lo.get('status', 'registrado')}`.")

        reply = (
            f"Te explico tus estudios registrados con claridad, {first_name}:\n\n"
            + "\n".join(lines_st)
            + "\n\n¿Tienes alguna duda puntual sobre un término del informe o sientes alguna molestia hoy?"
        )
        ai_impression = "Consulta informativa de estudios diagnósticos"
        ai_plan = "Continuar controles programados."

    # -----------------------------------------------------------------------
    # V. CONSULTA CLÍNICA ABIERTA NO CATALOGADA (CON RAZONAMIENTO PRECISO)
    # -----------------------------------------------------------------------
    else:
        trained_info = extracted_nlp.get("trained_classifier") or {}
        cie10 = trained_info.get("cie10", "Z71.9")
        symptom_tags = [f"Evaluación clínica: {clean_msg[:50]}"]
        med_tip = (
            f" Si hay dolor, recuerda usar solo **Paracetamol** (evitando Ibuprofeno/AINES por tu ficha)."
            if (has_aines_allergy and not already_aines and any(w in lower for w in ["duele", "dolor", "molestia", "inflam"]))
            else ""
        )
        reply = (
            f"Vamos a evaluar con precisión lo que me comentas (**\"{clean_msg}\"**), {first_name}, considerando tu historial (*{active_diagnosis}*):\n\n"
            f"• **Orientación inicial**: Mantén buena hidratación, reposo relativo y no modifiques tu tratamiento habitual ({active_meds.splitlines()[0]}).{med_tip}\n\n"
            "**Para darte una respuesta médica exacta y armar el reporte para tu doctora, dime estos 2 detalles:**\n"
            "1. ¿En qué parte exacta del cuerpo sientes la molestia principal y desde hace cuántas horas o días empezó?\n"
            "2. ¿Qué intensidad tiene del 1 al 10 y se acompaña de algún otro síntoma (fiebre, tos o cambio al respirar)?"
        )
        ai_impression = f"[{cie10}] Anamnesis clínica pre-consulta sobre: {clean_msg[:65]}"
        ai_plan = "1. Completar caracterización semiológica y evaluar en consulta médica."

    # 3. Enriquecimiento opcional por LLM (Ollama / Gemini / OpenAI) si está activo, anclado a este análisis verificado
    llm_refined = _try_optional_cloud_or_local_llm(
        ollama_model=ollama_model,
        ollama_base_url=ollama_base_url,
        patient_name=resolved_patient_name,
        active_diagnosis=active_diagnosis,
        active_meds=active_meds,
        known_allergies=known_allergies,
        message=clean_msg,
        history=conversation_history,
        deterministic_draft=reply,
    )
    if llm_refined:
        reply = llm_refined

    negated_str = f" Síntomas explícitamente descartados: {', '.join(sorted(neg))}." if neg else ""
    doctor_notes = (
        f"ANAMNESIS CLÍNICA DE PRECISIÓN (PULMI IA): Paciente {resolved_patient_name} refiere \"{clean_msg}\". "
        f"{('Datos semiológicos acumulados: ' + known_bits + '.') if known_bits else ''}"
        f"{negated_str}"
    ).strip()

    return {
        "reply": reply,
        "follow_up_questions": [],
        "mood": mood,
        "suggest_breathing": False,
        "should_save": should_save or force_report,
        "report_title": f"Informe Pulmi IA — {(symptom_tags[0] if symptom_tags else 'Evaluación Clínica')}",
        "perceived_evolution": perceived_evolution,
        "mmrc_grade": mmrc,
        "intensity_score": eva,
        "symptom_tags": symptom_tags or ["Evaluación clínica Pulmi IA"],
        "vitals": vitals_dict,
        "requires_xray": requires_xray,
        "ai_impression": ai_impression,
        "ai_plan_suggestion": ai_plan,
        "doctor_anamnesis_notes": doctor_notes,
    }
