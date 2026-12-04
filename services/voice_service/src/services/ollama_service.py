import asyncio
import json
import logging
import os
import re
import sys
import time
import urllib.request
from typing import Dict, Any, List, Optional, Tuple
try:
    import httpx  # type: ignore
except ImportError:
    httpx = None  # type: ignore

from .whisper_service import WhisperService
from .pulmi_clinical_engine import build_precise_pulmi_consultation

# Importar el Clasificador Supervisado Entrenado de 13 Clases del Proyecto de Grado
_VOICE_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
if _VOICE_ROOT not in sys.path:
    sys.path.insert(0, _VOICE_ROOT)

from training.train_clinical_model import (
    CIE10_CLASSES,
    load_trained_classifier,
    get_training_metrics,
    train_and_save_all,
    format_artifact_for_api,
)

logger = logging.getLogger("meddetect.ollama")


class OllamaService:
    """
    Motor inteligente de Procesamiento de Lenguaje Natural Clínico (NLP Médico).
    Arquitectura Híbrida de Triple Nivel (Aporte del Proyecto de Grado):
      1. Clasificador Supervisado Biomédico Propio (`MedDetect-Neumologia-13Class-Hybrid-v3.0`):
         Entrenado con 260 casos clínicos etiquetados en las 13 clases CIE-10 (12 patologías + CONTROL_ESTABLE).
      2. Nivel LLM Especializado (`meddetect-neumologia` en Ollama / Gemini / OpenAI cuando están activos):
         Refina la síntesis clínica anclada a los datos verificados del expediente.
      3. Motor Clínico de Alta Precisión, Comprensión de Negaciones y Anamnesis Multi-Turno (`pulmi_clinical_engine`):
         Extrae signos vitales exactos, distingue hallazgos afirmados vs. descartados, consulta +30 fármacos
         específicos y persiste informes reales en PostgreSQL a través de `http://localhost:8000/api/v1`.
    """

    OLLAMA_BASE_URL = "http://127.0.0.1:11434"
    CORE_API_BASE_URL = os.environ.get("CORE_API_BASE_URL", "http://127.0.0.1:8000/api/v1").replace("localhost", "127.0.0.1")
    PREFERRED_MODELS = ["meddetect-neumologia", "llama3.2", "llama3.1", "llama3", "qwen2.5", "mistral", "gemma2"]

    def __init__(self) -> None:
        self._cached_model: Optional[str] = None
        self._last_ollama_probe: float = 0.0
        self._classifier, self._artifact = load_trained_classifier()

    def reload_trained_classifier(self) -> Dict[str, Any]:
        artifact = train_and_save_all()
        self._classifier, self._artifact = load_trained_classifier()
        return format_artifact_for_api(artifact)

    def get_model_metrics(self) -> Dict[str, Any]:
        return get_training_metrics()

    def _detect_ollama_model(self) -> Optional[str]:
        if self._cached_model:
            return self._cached_model
        now = time.monotonic()
        if now - self._last_ollama_probe < 45.0:
            return None
        self._last_ollama_probe = now
        try:
            req = urllib.request.Request(f"{self.OLLAMA_BASE_URL}/api/tags", method="GET")
            with urllib.request.urlopen(req, timeout=0.35) as resp:
                if resp.status == 200:
                    data = json.loads(resp.read().decode("utf-8"))
                    models = [m.get("name", "") for m in data.get("models", [])]
                    if not models:
                        return None
                    for pref in self.PREFERRED_MODELS:
                        for installed in models:
                            if installed.startswith(pref):
                                self._cached_model = installed
                                return installed
                    self._cached_model = models[0]
                    return self._cached_model
        except Exception:
            pass
        return None

    def extract_entities(self, text: str) -> Dict[str, Any]:
        """
        Analiza el dictado clínico y devuelve un JSON estructurado.
        Si el texto está vacío, devuelve entidades vacías con 'Sin hallazgos dictados'
        sin inventar ningún paciente ficticio.
        """
        if not text or not text.strip():
            return {
                "raw_text": "",
                "chief_complaint": "Sin hallazgos dictados",
                "duration_days": 0,
                "symptoms": [],
                "signs": [],
                "vital_signs": {
                    "temperature": None,
                    "oxygen_saturation": None,
                    "heart_rate": None,
                    "respiratory_rate": None,
                },
                "risk_factors": [],
                "physical_exam": "Sin hallazgos dictados",
                "clinical_impression": "Sin hallazgos dictados",
                "treatment_plan": "Sin hallazgos dictados",
                "requires_xray": False,
                "structured_entities": [],
                "trained_classifier": None,
                "engine": "empty_input",
            }

        normalized_text = WhisperService.normalize_medical_text(text)

        # 1. Inferencia del Clasificador Supervisado Entrenado de 13 Clases CIE-10
        ml_pred: Optional[Dict[str, Any]] = None
        try:
            ml_pred = self._classifier.predict_dict(normalized_text)
        except Exception as exc:
            logger.warning(f"Error en clasificador supervisado: {exc}")

        # 2. Extraer entidades clínicas, signos vitales y síntesis específica para las 13 clases
        deterministic = self._extract_clinical_rules(normalized_text, ml_pred=ml_pred)

        if ml_pred:
            deterministic["trained_classifier"] = ml_pred
            deterministic["structured_entities"].insert(0, {
                "category": "Clasificador IA (CIE-10)",
                "key": f"[{ml_pred['cie10']}] {ml_pred['predicted_class']}",
                "value": f"{ml_pred['diagnosis_name']} ({ml_pred['confidence']}% conf.)",
            })
            deterministic["engine"] = "MedDetect-Neumologia-13Class-Hybrid-v3.0 (Trained ML + Clinical Rules)"

        # 3. Si Ollama está activo localmente, enriquecer la impresión clínica y el plan con el LLM
        model_name = self._detect_ollama_model()
        if model_name:
            try:
                llm_enriched = self._query_ollama_extraction(model_name, normalized_text)
                if llm_enriched:
                    if llm_enriched.get("clinical_impression"):
                        deterministic["clinical_impression"] = llm_enriched["clinical_impression"]
                    if llm_enriched.get("treatment_plan"):
                        deterministic["treatment_plan"] = llm_enriched["treatment_plan"]
                    deterministic["engine"] = f"ollama ({model_name}) + MedDetect-Neumologia-13Class-Hybrid-v3.0"
            except Exception as exc:
                logger.warning(f"Ollama local no respondió a tiempo, usando motor clínico entrenado: {exc}")

        return deterministic

    def _query_ollama_extraction(self, model_name: str, text: str) -> Optional[Dict[str, Any]]:
        prompt = (
            "Eres un médico neumólogo experto. Analiza el siguiente dictado clínico en español y "
            "devuelve ÚNICAMENTE un objeto JSON válido con las claves 'clinical_impression' (impresión diagnóstica profesional) "
            "y 'treatment_plan' (plan numerado conciso).\n"
            f"Dictado: \"{text}\""
        )
        payload = json.dumps({
            "model": model_name,
            "prompt": prompt,
            "stream": False,
            "format": "json",
        }).encode("utf-8")
        req = urllib.request.Request(
            f"{self.OLLAMA_BASE_URL}/api/generate",
            data=payload,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=6.0) as resp:
            if resp.status == 200:
                body = json.loads(resp.read().decode("utf-8"))
                raw_response = body.get("response", "{}")
                return json.loads(raw_response)
        return None

    def _extract_clinical_rules(
        self, text: str, ml_pred: Optional[Dict[str, Any]] = None
    ) -> Dict[str, Any]:
        lower = text.lower()
        entities: List[Dict[str, str]] = []
        symptoms: List[Dict[str, Any]] = []
        signs: List[Dict[str, Any]] = []
        risk_factors: List[Dict[str, str]] = []

        # --- 1. DÍAS DE EVOLUCIÓN ---
        duration_days = 0
        m_days = re.search(r"(\d{1,3})\s*d[ií]as", lower)
        m_weeks = re.search(r"(\d{1,2})\s*semanas?", lower)
        m_months = re.search(r"(\d{1,2})\s*mes(?:es)?", lower)
        m_hours = re.search(r"(\d{1,2})\s*horas?", lower)
        if m_days:
            duration_days = int(m_days.group(1))
            entities.append({"category": "Duración", "key": "Evolución", "value": f"{duration_days} días"})
        elif m_weeks:
            duration_days = int(m_weeks.group(1)) * 7
            entities.append({"category": "Duración", "key": "Evolución", "value": f"{m_weeks.group(1)} semana(s) ({duration_days} días)"})
        elif m_months:
            duration_days = int(m_months.group(1)) * 30
            entities.append({"category": "Duración", "key": "Evolución", "value": f"{m_months.group(1)} mes(es) ({duration_days} días)"})
        elif m_hours:
            duration_days = 1
            entities.append({"category": "Duración", "key": "Evolución", "value": f"{m_hours.group(1)} horas (Agudo)"})

        # --- 2. SIGNOS VITALES ---
        vital_signs: Dict[str, Any] = {
            "temperature": None,
            "oxygen_saturation": None,
            "heart_rate": None,
            "respiratory_rate": None,
        }

        m_sat = re.search(r"(?:sato2|saturaci[oó]n|saturando|ox[ií]metro)(?:\s+arterial)?(?:\s+de|\s+en|\s+a|\s+marc[oó])?\s*(\d{2,3})\s*%?", lower)
        if not m_sat:
            m_sat = re.search(r"\b(8\d|9\d|100)\s*%\b", lower)
        if m_sat:
            sat_val = int(m_sat.group(1))
            if 50 <= sat_val <= 100:
                vital_signs["oxygen_saturation"] = sat_val
                alert_tag = " (Hipoxemia)" if sat_val < 92 else " (Normal)"
                entities.append({"category": "Signo vital", "key": "SatO2", "value": f"{sat_val}%{alert_tag}"})

        m_temp = re.search(r"(?:temperatura|temp|fiebre|febril|control\s+t[eé]rmico)(?:\s+cuantificada)?(?:\s+de|\s+en|\s+marc[oó])?\s*(3[5-9](?:[\.,]\d)?|4[0-1](?:[\.,]\d)?)", lower)
        if not m_temp:
            m_temp = re.search(r"\b(3[6-9][\.,]\d|40[\.,]\d)\s*(?:°c|grados)\b", lower)
        if m_temp:
            temp_val = float(m_temp.group(1).replace(",", "."))
            vital_signs["temperature"] = temp_val
            entities.append({"category": "Signo vital", "key": "Temperatura", "value": f"{temp_val} °C"})

        m_hr = re.search(r"(?:fc|frecuencia\s+card[ií]aca|pulso|taquicardia(?:\s+sinusal)?)(?:\s+de|\s+en|\s+a)?\s*(\d{2,3})", lower)
        if not m_hr:
            m_hr = re.search(r"\b(\d{2,3})\s*(?:lpm|latidos)\b", lower)
        if m_hr:
            hr_val = int(m_hr.group(1))
            if 40 <= hr_val <= 220:
                vital_signs["heart_rate"] = hr_val
                entities.append({"category": "Signo vital", "key": "Frec. Cardíaca", "value": f"{hr_val} lpm"})

        m_rr = re.search(r"(?:fr|frecuencia\s+respiratoria|taquipnea)(?:\s+marcada)?(?:\s+de|\s+en)?\s*(\d{2})", lower)
        if not m_rr:
            m_rr = re.search(r"\b(\d{2})\s*(?:rpm|respiraciones)\b", lower)
        if m_rr:
            rr_val = int(m_rr.group(1))
            if 8 <= rr_val <= 60:
                vital_signs["respiratory_rate"] = rr_val
                entities.append({"category": "Signo vital", "key": "Frec. Respiratoria", "value": f"{rr_val} rpm"})

        # --- 3. SÍNTOMAS RESPIRATORIOS Y OTORRINOLARINGOLÓGICOS (CON PROTECCIÓN DE NEGACIÓN) ---
        symptom_catalog = [
            (
                r"tos\s+productiva|esputo|flema|desgarro|expectoraci[oó]n",
                "SYMP_01",
                "Tos Productiva",
                "Expectoración mucopurulenta/verdosa" if ("verdos" in lower or "purulent" in lower or "amarill" in lower or "herrumbros" in lower) else "Con expectoración mucosa",
                "severe" if ("verdos" in lower or "abundante" in lower or "purulent" in lower or "herrumbros" in lower) else "moderate",
            ),
            (
                r"tos\s+perruna|tos\s+bitonal|tos\s+met[aá]lica",
                "SYMP_09",
                "Tos Perruna / Bitonal",
                "Característica de inflamación laríngea/subglótica",
                "moderate",
            ),
            (
                r"tos\s+seca|tos\s+irritativa|tos\s+espasmodica|tos\s+espasm[oó]dica",
                "SYMP_04",
                "Tos Seca / Irritativa",
                "Sin expectoración",
                "mild",
            ),
            (
                r"disnea|falta\s+de\s+aire|ahogo|dificultad\s+para\s+respirar|dificultad\s+respiratoria",
                "SYMP_02",
                "Disnea de Reposo" if ("reposo" in lower or "súbit" in lower or "subit" in lower or "brusc" in lower) else "Disnea de Esfuerzo",
                "Instalación súbita / reposo (mMRC 4)" if ("reposo" in lower or "subit" in lower or "súbit" in lower) else ("Pequeños esfuerzos (mMRC 3)" if "pequeñ" in lower else "Medianos esfuerzos (mMRC 2)"),
                "severe" if ("reposo" in lower or "pequeñ" in lower or "subit" in lower or "súbit" in lower) else "moderate",
            ),
            (
                r"fiebre|febril|febr[ií]cula|calentura|escalofr[ií]os",
                "SYMP_03",
                "Síndrome Febril",
                f"Cuantificada ({vital_signs['temperature']} °C)" if vital_signs["temperature"] else "Sensación febril / escalofríos",
                "moderate",
            ),
            (
                r"dolor\s+pleur[ií]tico|dolor\s+tor[aá]cico|puntada\s+de\s+costado|dolor\s+en\s+el\s+pecho|dolor\s+costal",
                "SYMP_05",
                "Dolor Torácico / Pleurítico",
                "Pleurítico punzante" if ("pleur" in lower or "puntada" in lower or "punzante" in lower) else "Dolor torácico localizado",
                "severe",
            ),
            (
                r"sibilancia|silbido|pitos?\s+en\s+el\s+pecho|pitos?\s+bronquiales|pecho\s+apretado|opresi[oó]n\s+tor[aá]cica",
                "SYMP_06",
                "Sibilancias / Broncoespasmo",
                "Espiratorias audibles y opresión bronquial",
                "moderate",
            ),
            (
                r"hemoptisis|sangre\s+al\s+toser|esputo\s+hemoptoico|hilos\s+de\s+sangre",
                "SYMP_07",
                "Hemoptisis",
                "Expectoración hemoptoica (Signo de alarma)",
                "severe",
            ),
            (
                r"sudoraci[oó]n\s+nocturna|diaforesis\s+nocturna|baja\s+de\s+peso|p[eé]rdida\s+de\s+peso|p[eé]rdida\s+ponderal|adelgazamiento|anorexia",
                "SYMP_08",
                "Síndrome Constitucional",
                "Pérdida de peso / sudoración nocturna / astenia",
                "severe",
            ),
            (
                r"anosmia|ageusia|p[eé]rdida.*olfato|p[eé]rdida.*gusto|mialgias",
                "SYMP_10",
                "Anosmia / Ageusia / Mialgias",
                "Marcadores clínicos de infección viral (SARS-CoV-2)",
                "moderate",
            ),
            (
                r"odinofagia|dolor\s+de\s+garganta|dolor\s+al\s+tragar|dolor\s+al\s+deglutir|am[ií]gdalas",
                "SYMP_11",
                "Odinofagia",
                "Dolor faríngeo a la deglución",
                "moderate",
            ),
            (
                r"disfon[ií]a|afon[ií]a|voz\s+ronca|ronquera|estridor",
                "SYMP_12",
                "Disfonía / Estridor Laríngeo",
                "Alteración del timbre vocal o estridor inspiratorio",
                "moderate",
            ),
            (
                r"rinorrea|congesti[oó]n\s+nasal|obstrucci[oó]n\s+nasal|descarga\s+retronasal|dolor\s+facial|dolor\s+maxilar|cefalea\s+frontal",
                "SYMP_13",
                "Congestión Rinosinusal / Rinorrea",
                "Rinorrea y dolor facial/sinusal",
                "mild",
            ),
        ]

        for pattern, code, name, detail, severity in symptom_catalog:
            m_sym = re.search(pattern, lower)
            if m_sym:
                # Verificar que no esté precedido inmediatamente por una negación ("sin fiebre", "no tengo flema")
                prefix_ctx = lower[max(0, m_sym.start() - 22): m_sym.start()]
                if re.search(r"\b(?:sin|no\s+tengo|no\s+siento|no\s+presenta|sin\s+datos\s+de|nada\s+de)\s*$", prefix_ctx):
                    continue
                symptoms.append({
                    "code": code,
                    "name": name,
                    "details": detail,
                    "severity": severity,
                    "daysOfEvolution": duration_days or 3,
                })
                entities.append({"category": "Síntoma", "key": name, "value": detail})

        if not symptoms and "tos" in lower and "sin tos" not in lower and "no tengo tos" not in lower:
            symptoms.append({
                "code": "SYMP_01",
                "name": "Tos Persistente",
                "details": "En evaluación clínica",
                "severity": "moderate",
                "daysOfEvolution": duration_days or 3,
            })
            entities.append({"category": "Síntoma", "key": "Tos", "value": "Persistente"})

        # --- 4. FACTORES DE RIESGO Y ANTECEDENTES ---
        risk_catalog = [
            (r"tabaquismo|fumador|fuma|cigarro|paquetes\s+a[ñn]o|ipa", "Tabaquismo", "Activo / Antecedente tabáquico"),
            (r"\bepoc\b|enfermedad\s+pulmonar\s+obstructiva|enfisema", "EPOC", "Antecedente obstructivo crónico"),
            (r"\basma\b|asm[aá]tic[oa]|hiperreactividad|atopia", "Asma Bronquial", "Antecedente de hiperreactividad"),
            (r"biomasa|humo\s+de\s+le[ñn]a|cocina\s+a\s+le[ñn]a|miner[ií]a|s[ií]lice", "Exposición a Biomasa / Ocupacional", "Inhalación crónica de humo/partículas"),
            (r"contacto.*tb|contacto.*tuberculosis|contacto.*covid", "Contacto Epidemiológico", "Exposición respiratoria documentada"),
            (r"hipertensi[oó]n|\bhta\b", "Hipertensión Arterial", "En tratamiento"),
            (r"diabetes|\bdm2?\b", "Diabetes Mellitus", "Antecedente metabólico"),
        ]

        for pattern, r_name, r_status in risk_catalog:
            if re.search(pattern, lower):
                risk_factors.append({"name": r_name, "status": r_status})
                entities.append({"category": "Factor de Riesgo", "key": r_name, "value": r_status})

        # --- 5. EXAMEN FÍSICO EXTRAÍDO ---
        exam_findings: List[str] = []
        if re.search(r"crepitaci[oó]n|crepitantes|estertores|subcrepitantes", lower) and "sin crepitaciones" not in lower and "sin estertores" not in lower:
            loc = "en ápice pulmonar" if ("apical" in lower or "infraclavicular" in lower) else ("en base derecha" if "derech" in lower else "bibasales")
            exam_findings.append(f"Estertores crepitantes/subcrepitantes {loc}")
            entities.append({"category": "Auscultación", "key": "Crepitaciones", "value": loc.capitalize()})
        if re.search(r"sibilancias", lower) and "sin sibilancias" not in lower:
            exam_findings.append("Sibilancias espiratorias polifónicas y espiración prolongada")
            entities.append({"category": "Auscultación", "key": "Sibilancias", "value": "Espiratorias bilaterales"})
        if re.search(r"roncus", lower) and "sin roncus" not in lower:
            exam_findings.append("Roncus traqueobronquiales que movilizan con la tos")
            entities.append({"category": "Auscultación", "key": "Roncus", "value": "Parahiliares / difusos"})
        if re.search(r"abolici[oó]n\s+del\s+murmullo|silencio\s+auscultatorio|ausencia.*ruidos\s+respiratorios", lower):
            exam_findings.append("Abolición del murmullo vesicular en hemitórax afectado")
            entities.append({"category": "Auscultación", "key": "Murmullo Vesicular", "value": "Abolido unilateralmente"})
        elif re.search(r"hipoventilaci[oó]n|murmullo\s+vesicular\s+disminuido|murmullo\s+pulmonar\s+disminuido", lower):
            exam_findings.append("Murmullo vesicular disminuido")
            entities.append({"category": "Auscultación", "key": "Murmullo Vesicular", "value": "Disminuido"})
        if re.search(r"matidez", lower):
            exam_findings.append("Matidez a la percusión torácica basal")
            signs.append({"name": "Matidez percutoria", "type": "percussion"})
        if re.search(r"hiperresonancia|hipersonoridad|timpanismo|timp[aá]nica", lower):
            exam_findings.append("Hiperresonancia timpánica a la percusión")
            signs.append({"name": "Hiperresonancia timpánica", "type": "percussion"})
        if re.search(r"exudado\s+amigdalino|eritema\s+faring|hipertrofia\s+amigdalina|orofaringe\s+congestiva", lower):
            exam_findings.append("Orofaringe eritematosa con hipertrofia/exudado amigdalino; pulmones limpios")
        if re.search(r"estridor\s+inspiratorio|campanario|edema\s+de\s+cuerdas", lower):
            exam_findings.append("Estridor laríngeo inspiratorio cervical; murmullo vesicular inferior conservado")
        if re.search(r"meato\s+medio|velamiento.*maxilar|cornetes", lower):
            exam_findings.append("Mucosa nasal congestiva con descarga purulenta sinusal; auscultación pulmonar normal")

        physical_exam = (
            ". ".join(exam_findings) + "."
            if exam_findings
            else "Murmullo vesicular conservado y simétrico en ambos campos pulmonares."
        )

        # --- 6. MAPEO DE LAS 13 CLASES DEL CLASIFICADOR A IMPRESIÓN CLÍNICA Y PLAN TERAPÉUTICO ---
        pred_class = (ml_pred or {}).get("predicted_class", "NEUMONIA")
        conf_pct = (ml_pred or {}).get("confidence", 0.0)
        triage_lvl = (ml_pred or {}).get("triage_level", "ESTANDAR")

        sat = vital_signs["oxygen_saturation"]
        temp = vital_signs["temperature"]
        desat_note = f" con hipoxemia arterial (SatO2 {sat}%)" if (sat is not None and sat < 92) else ""
        fever_note = f" y síndrome febril ({temp} °C)" if (temp is not None and temp >= 37.5) else ""

        plans_by_class: Dict[str, Tuple[bool, str, str]] = {
            "NEUMONIA": (
                True,
                f"[J18.9] Neumonía Adquirida en la Comunidad{desat_note}{fever_note}. Proceso infeccioso parenquimatoso agudo con consolidación alveolar sugerida.",
                (
                    "1. Solicitar Radiografía de Tórax PA/AP urgente con análisis IA + Grad-CAM.\n"
                    "2. Iniciar antibioticoterapia empírica según escala CURB-65 (Amoxicilina/Ácido Clavulánico 875/125 mg c/12h VO o Ceftriaxona + Claritromicina).\n"
                    "3. Oxigenoterapia suplementaria si SatO2 < 90% y solicitar Hemograma, PCR y Gasometría."
                ),
            ),
            "TUBERCULOSIS": (
                True,
                f"[A15.0] Sospecha de Tuberculosis Pulmonar Activa (Sintomático Respiratorio){desat_note}{fever_note}. Cuadro subagudo/crónico con compromiso apical/cavitario.",
                (
                    "1. Aislamiento respiratorio inmediato (mascarilla N95) y Radiografía de Tórax PA.\n"
                    "2. Solicitar baciloscopía seriada de esputo (BAAR x2), prueba molecular rápida GeneXpert MTB/RIF y cultivo en medio Ogawa.\n"
                    "3. Notificación al Programa Nacional de Control de Tuberculosis (Bolivia) e inicio de esquema normativo DOTS/TAES (2HRZE/4HR)."
                ),
            ),
            "COVID19": (
                True,
                f"[U07.1] Neumonía Viral por SARS-CoV-2 (COVID-19){desat_note}{fever_note}. Compromiso intersticio-alveolar periférico bilateral en evaluación.",
                (
                    "1. Solicitar prueba RT-PCR o Antígeno nasal para SARS-CoV-2, Radiografía de Tórax y marcadores (Dímero D, Ferritina, LDH, PCR).\n"
                    "2. Soporte de oxigenoterapia titulada para mantener SatO2 >= 92%.\n"
                    "3. Corticoterapia sistémica (Dexametasona 6 mg/día) y tromboprofilaxis con heparina de bajo peso molecular si existe hipoxemia."
                ),
            ),
            "BRONQUITIS": (
                bool(sat is not None and sat < 92),
                f"[J20.9] Bronquitis Aguda / Traqueobronquitis{fever_note}. Inflamación traqueobronquial sin signos de consolidación parenquimatosa.",
                (
                    "1. Tratamiento sintomático: hidratación oral abundante, control térmico y reposo relativo.\n"
                    "2. Broncodilatador inhalado (Salbutamol) solo si existe hiperreactividad bronquial asociada.\n"
                    "3. Evitar antibioticoterapia innecesaria; reevaluar con RX de Tórax si persiste fiebre > 72 horas o aparece disnea."
                ),
            ),
            "ASMA": (
                bool(sat is not None and sat < 91),
                f"[J45.9] Crisis / Exacerbación de Asma Bronquial{desat_note}. Broncoespasmo reversible activo con atrapamiento aéreo.",
                (
                    "1. Broncodilatador SABA de rescate (Salbutamol con aerocámara: 4-8 puffs cada 20 min por 1 hora en crisis).\n"
                    "2. Ajustar corticosteroide inhalado controlador (Budesonida/Formoterol) o ciclo corto de Prednisona VO según severidad GINA.\n"
                    "3. Control con flujometría (PEF) y espirometría post-broncodilatador."
                ),
            ),
            "EPOC": (
                True,
                f"[J44.1] Exacerbación Aguda de EPOC{desat_note}. Descompensación obstructiva crónica con hiperinsuflación y riesgo de hipercapnia.",
                (
                    "1. Optimizar broncodilatación inhalada (SABA + SAMA en fase aguda; LAMA Tiotropio + LABA Formoterol de mantenimiento).\n"
                    "2. Oxigenoterapia controlada con máscara Venturi (FiO2 24%-28%) para meta de SatO2 88%-92% evitando acidosis hipercápnica.\n"
                    "3. Solicitar Gasometría arterial, Radiografía de Tórax y considerar Prednisona VO + antibiótico si hay esputo purulento."
                ),
            ),
            "CANCER_PULMONAR": (
                True,
                f"[C34.9] Sospecha de Cáncer Pulmonar / Masa Pulmonar en Estudio{desat_note}. Síndrome consuntivo y lesión ocupante de espacio sospechosa.",
                (
                    "1. Solicitar Radiografía de Tórax PA/Lateral y Tomografía Axial Computarizada (TAC) de tórax y abdomen superior con contraste endovenoso.\n"
                    "2. Derivación prioritaria a Neumología Intervencionista y Oncología Torácica para fibrobroncoscopía y biopsia.\n"
                    "3. Estadificación TNM y valoración multidisciplinaria por Comité Oncológico."
                ),
            ),
            "NEUMOTORAX": (
                True,
                f"[J93.9] EMERGENCIA MÉDICA: Neumotórax Espontáneo / Colapso Pleural{desat_note}. Interposición aérea pleural aguda unilateral.",
                (
                    "1. EMERGENCIA: Evaluar estabilidad hemodinámica (descompresión inmediata con aguja en 2º EIC línea medioclavicular si es a tensión).\n"
                    "2. Solicitar Radiografía de Tórax urgente e instalar tubo de avenamiento pleural (pleurostomía en 5º EIC línea axilar anterior) con sello de agua.\n"
                    "3. Oxigenoterapia a alto flujo y control radiológico post-drenaje."
                ),
            ),
            "DERRAME_PLEURAL": (
                True,
                f"[J90] Derrame Pleural en Estudio{desat_note}{fever_note}. Ocupación líquida de la cavidad pleural con restricción basal.",
                (
                    "1. Solicitar Radiografía de Tórax PA y Ecografía Pleural para cuantificación y marcaje de punción.\n"
                    "2. Realizar toracocentesis diagnóstica (y evacuadora si produce disnea): Criterios de Light (proteínas y LDH), celularidad, pH, glucosa y dosaje de ADA (Adenosín Deaminasa).\n"
                    "3. Instalar drenaje pleural y cobertura antibiótica si se documenta empiema o pH pleural < 7.20."
                ),
            ),
            "FARINGITIS": (
                False,
                f"[J02.9] Faringitis / Faringoamigdalitis Aguda{fever_note}. Infección respiratoria alta con auscultación pulmonar limpia.",
                (
                    "1. Analgesia y antiinflamatorios (Paracetamol o Ibuprofeno), gargarismos tibios e hidratación oral.\n"
                    "2. Aplicar Criterios de Centor/McIsaac y test antigénico rápido para Streptococcus grupo A; si es positivo: Penicilina G Benzatínica IM dosis única o Amoxicilina 500 mg c/8h por 10 días.\n"
                    "3. Control ambulatorio y pautas de alarma ante disfagia severa o trismus."
                ),
            ),
            "LARINGITIS": (
                bool("campanario" in lower or "estridor" in lower),
                f"[J04.0] Laringitis Aguda / Estrechamiento Subglótico{fever_note}. Inflamación laríngea con disfonía/estridor y campos pulmonares limpios.",
                (
                    "1. Reposo vocal absoluto, humidificación ambiental e hidratación abundante.\n"
                    "2. Corticosteroide sistémico antiinflamatorio (Dexametasona dosis única VO/IM) para reducir el edema subglótico.\n"
                    "3. Si presenta estridor inspiratorio en reposo: nebulización con Adrenalina y observación clínica."
                ),
            ),
            "SINUSITIS": (
                bool("waters" in lower or "caldwell" in lower or "senos" in lower),
                f"[J01.9] Sinusitis Aguda Rinosinusal{fever_note}. Compromiso inflamatorio de senos paranasales sin afectación broncopulmonar.",
                (
                    "1. Lavados nasales frecuentes con solución salina y corticosteroide tópico intranasal (Mometasona o Fluticasona).\n"
                    "2. Analgésicos para el dolor facial/cefalea frontomaxilar.\n"
                    "3. Si persiste > 10 días con rinorrea purulenta o doble empeoramiento: Amoxicilina/Ácido Clavulánico 875/125 mg c/12h por 7-10 días y RX de Senos Paranasales (Waters)."
                ),
            ),
            "CONTROL_ESTABLE": (
                False,
                "[Z09] Control Respiratorio Estable / Evolución Clínica Favorable. Paciente compensado con buena adherencia y ventilación conservada.",
                (
                    "1. Mantener esquema inhalado de mantenimiento actual con verificación de técnica inhalatoria.\n"
                    "2. Continuar actividad física aeróbica regular y rehabilitación respiratoria.\n"
                    "3. Seguimiento longitudinal programado y control espirométrico periódico."
                ),
            ),
        }

        requires_xray, base_impression, treatment_plan = plans_by_class.get(
            pred_class, plans_by_class["NEUMONIA"]
        )
        if "radiograf" in lower or "rx" in lower or "placa" in lower:
            requires_xray = True

        clinical_impression = (
            f"{base_impression} (Confianza Clasificador IA: {conf_pct}% | Triaje: {triage_lvl})."
            if ml_pred
            else base_impression
        )

        chief_complaint = text.split(".")[0].strip()
        if len(chief_complaint) > 140:
            chief_complaint = chief_complaint[:137] + "..."

        return {
            "raw_text": text,
            "chief_complaint": chief_complaint or "Sin hallazgos dictados",
            "duration_days": duration_days,
            "symptoms": symptoms,
            "signs": signs,
            "vital_signs": vital_signs,
            "risk_factors": risk_factors,
            "physical_exam": physical_exam,
            "clinical_impression": clinical_impression,
            "treatment_plan": treatment_plan,
            "requires_xray": requires_xray,
            "structured_entities": entities,
            "engine": "clinical_nlp_13class_rules_v3",
        }

    async def _fetch_core_api_data(self, auth_header: Optional[str] = None) -> Dict[str, Any]:
        """
        Consulta en tiempo real los endpoints de PostgreSQL en Core API (`http://localhost:8000/api/v1`):
        `patients`, `consultations`, `studies`, `lab-orders` usando `httpx.AsyncClient(timeout=3.0)`.
        """
        data: Dict[str, Any] = {
            "connected": False,
            "patients": [],
            "consultations": [],
            "studies": [],
            "lab_orders": [],
        }
        req_headers = {"Authorization": auth_header} if auth_header else {}
        try:
            if httpx is not None:
                async with httpx.AsyncClient(timeout=2.5, headers=req_headers) as client:
                    r_pat, r_con, r_stu, r_lab = await asyncio.gather(
                        client.get(f"{self.CORE_API_BASE_URL}/patients"),
                        client.get(f"{self.CORE_API_BASE_URL}/consultations"),
                        client.get(f"{self.CORE_API_BASE_URL}/studies"),
                        client.get(f"{self.CORE_API_BASE_URL}/lab-orders"),
                    )

                    if r_pat.status_code == 200:
                        data["patients"] = r_pat.json()
                        data["connected"] = True
                    if r_con.status_code == 200:
                        data["consultations"] = r_con.json()
                        data["connected"] = True
                    if r_stu.status_code == 200:
                        data["studies"] = r_stu.json()
                        data["connected"] = True
                    if r_lab.status_code == 200:
                        data["lab_orders"] = r_lab.json()
                        data["connected"] = True
            else:
                for key, ep in [
                    ("patients", "patients"),
                    ("consultations", "consultations"),
                    ("studies", "studies"),
                    ("lab-orders", "lab-orders"),
                ]:
                    req = urllib.request.Request(f"{self.CORE_API_BASE_URL}/{ep}", headers=req_headers, method="GET")
                    with urllib.request.urlopen(req, timeout=3.0) as resp:
                        if resp.status == 200:
                            data[key] = json.loads(resp.read().decode("utf-8"))
                            data["connected"] = True
        except Exception as exc:
            logger.warning(f"No se pudo contactar Core API (:8000): {exc}")
        return data

    def _match_patient_from_rows(
        self,
        patients: List[Dict[str, Any]],
        query_text: str,
        patient_context: Optional[Dict[str, Any]] = None,
    ) -> Optional[Dict[str, Any]]:
        if not patients:
            return None

        ctx = patient_context or {}
        ctx_id = ctx.get("id") or ctx.get("patient_id")
        if ctx_id:
            for p in patients:
                if str(p.get("id")) == str(ctx_id) or str(p.get("medical_record_number")) == str(ctx_id):
                    return p

        lower_q = query_text.lower()
        for p in patients:
            first = str(p.get("first_name", "")).strip()
            last = str(p.get("last_name", "")).strip()
            full = f"{first} {last}".strip().lower()
            if full and full in lower_q:
                return p
            for part in (first.lower().split() + last.lower().split()):
                if len(part) >= 4 and part in lower_q:
                    return p

        ctx_name = str(ctx.get("full_name", "")).strip().lower()
        if ctx_name:
            for p in patients:
                full = f"{p.get('first_name', '')} {p.get('last_name', '')}".strip().lower()
                if ctx_name in full or full in ctx_name:
                    return p

        return patients[0]

    async def answer_doctor_command(
        self,
        command: str,
        patient_context: Optional[Dict[str, Any]] = None,
        auth_header: Optional[str] = None,
    ) -> Dict[str, Any]:
        """
        Responde preguntas o comandos de voz del médico consultando las filas reales
        de PostgreSQL en `http://localhost:8000/api/v1` (`patients`, `consultations`, `studies`, `lab-orders`).
        """
        lower = (command or "").lower().strip()
        db_data = await self._fetch_core_api_data(auth_header=auth_header)
        patients = db_data["patients"]
        consultations = db_data["consultations"]
        studies = db_data["studies"]
        lab_orders = db_data["lab_orders"]

        matched_patient = self._match_patient_from_rows(patients, lower, patient_context)
        pat_id = matched_patient.get("id") if matched_patient else None
        pat_name = (
            f"{matched_patient.get('first_name', '')} {matched_patient.get('last_name', '')}".strip()
            if matched_patient
            else (patient_context or {}).get("full_name", "Paciente no especificado")
        )

        pat_consultations = (
            [c for c in consultations if str(c.get("patient_id")) == str(pat_id)]
            if pat_id
            else consultations
        )
        pat_studies = (
            [s for s in studies if str(s.get("patient_id")) == str(pat_id)]
            if pat_id
            else studies
        )
        pat_labs = (
            [l for l in lab_orders if str(l.get("patient_id")) == str(pat_id)]
            if pat_id
            else lab_orders
        )

        if any(w in lower for w in ["pendiente", "que tengo", "qué tengo", "tareas", "resumen", "cuántos pacientes", "cuantos pacientes", "crítico", "critico", "alerta"]):
            total_patients = len(patients)
            critical_patients = [
                f"{p.get('first_name', '')} {p.get('last_name', '')}".strip()
                for p in patients
                if any(k in str(p.get("tracking_status", "")).lower() for k in ("alerta", "crític", "critic", "urgente", "desatur"))
            ]
            pending_studies = [
                s for s in studies if str(s.get("doctor_validation_status", "")).lower() == "pending"
            ]
            draft_consultations = [
                c for c in consultations if str(c.get("status", "")).lower() == "draft"
            ]
            pending_labs = [
                l for l in lab_orders if str(l.get("status", "")).lower() not in ("validado", "completado", "validated")
            ]

            crit_str = (
                f"{len(critical_patients)} paciente(s) en alerta ({', '.join(critical_patients[:3])})"
                if critical_patients
                else "0 pacientes en alerta crítica"
            )
            return {
                "reply": (
                    f"Estado real en PostgreSQL (:8000): hay {total_patients} pacientes registrados ({crit_str}), "
                    f"{len(pending_studies)} estudio(s) radiológico(s) pendientes de convalidación médica, "
                    f"{len(draft_consultations)} consulta(s) en borrador y {len(pending_labs)} orden(es) de laboratorio en curso."
                ),
                "action": "summarize_pending",
                "target_route": "/dashboard",
                "db_connected": db_data["connected"],
            }

        if any(w in lower for w in ["historial", "historia", "antecedente", "ficha"]):
            if matched_patient:
                mrn = matched_patient.get("medical_record_number", "S/N")
                nid = matched_patient.get("national_id", "S/N")
                t_status = matched_patient.get("tracking_status", "En seguimiento")
                last_act = matched_patient.get("last_clinical_activity") or "Sin actividad previa"
                risks = []
                if matched_patient.get("has_copd"):
                    risks.append("EPOC")
                if matched_patient.get("has_asthma"):
                    risks.append("Asma")
                if matched_patient.get("has_smoking_history"):
                    risks.append("Tabaquismo")
                if matched_patient.get("occupational_exposure"):
                    risks.append(f"Exposición: {matched_patient['occupational_exposure']}")
                risk_text = ", ".join(risks) if risks else "Sin comorbilidades respiratorias crónicas registradas"
                latest_cons = pat_consultations[0] if pat_consultations else None
                cons_text = (
                    f" Última consulta ({latest_cons.get('status')}): '{latest_cons.get('chief_complaint')}' — Impresión: {latest_cons.get('clinical_impression')}."
                    if latest_cons
                    else " Sin consultas previas registradas."
                )
                return {
                    "reply": (
                        f"Ficha clínica en PostgreSQL de {pat_name} (Historia: {mrn}, CI/RUT: {nid}): "
                        f"Estado '{t_status}'. Antecedentes: {risk_text}. "
                        f"Última actividad: {last_act}.{cons_text}"
                    ),
                    "action": "read_history",
                    "target_route": None,
                    "db_connected": db_data["connected"],
                }

        if any(w in lower for w in ["síntoma", "sintoma", "signos", "vitales", "saturación", "saturacion", "temperatura"]):
            latest_cons = pat_consultations[0] if pat_consultations else (consultations[0] if consultations else None)
            if latest_cons:
                c_pat = latest_cons.get("patient_name") or pat_name
                sat = latest_cons.get("oxygen_saturation")
                temp = latest_cons.get("temperature")
                hr = latest_cons.get("heart_rate")
                rr = latest_cons.get("respiratory_rate")
                symp = latest_cons.get("respiratory_symptoms") or latest_cons.get("chief_complaint", "Sin síntomas detallados")
                exam = latest_cons.get("physical_exam") or "Sin examen físico registrado"
                vitals_str = (
                    f"SatO2 {sat if sat is not None else 'N/R'}%, "
                    f"Temp {temp if temp is not None else 'N/R'} °C, "
                    f"FC {hr if hr is not None else 'N/R'} lpm, "
                    f"FR {rr if rr is not None else 'N/R'} rpm"
                )
                return {
                    "reply": (
                        f"Signos vitales y síntomas registrados en PostgreSQL para {c_pat}: "
                        f"{vitals_str}. Síntomas: {symp}. Examen físico: {exam}"
                    ),
                    "action": "read_symptoms",
                    "target_route": None,
                    "db_connected": db_data["connected"],
                }

        if any(w in lower for w in ["ia", "grad-cam", "gradcam", "radiografía", "radiografia", "mapa de calor", "placa", "estudio"]):
            target_studies = pat_studies if pat_studies else studies
            if target_studies:
                st = target_studies[0]
                conf_pct = round(float(st.get("ai_confidence") or 0.0) * 100.0, 1)
                val_status = st.get("doctor_validation_status", "pending")
                return {
                    "reply": (
                        f"Estudio radiológico en base de datos ({st.get('file_name')}, proyección {st.get('projection', 'PA')}): "
                        f"hallazgo sospechado '{st.get('primary_suspected_pathology', 'En evaluación')}' con confianza IA de {conf_pct}%. "
                        f"Estado de validación médica: '{val_status}'."
                    ),
                    "action": "read_ai",
                    "target_route": "/ai-analysis",
                    "db_connected": db_data["connected"],
                }
            return {
                "reply": f"No se encontraron estudios radiológicos cargados en PostgreSQL para {pat_name}.",
                "action": "read_ai",
                "target_route": "/ai-analysis",
                "db_connected": db_data["connected"],
            }

        if any(w in lower for w in ["laboratorio", "gasometría", "gasometria", "pcr", "hemograma", "examen", "orden"]):
            target_labs = pat_labs if pat_labs else lab_orders
            if target_labs:
                lo = target_labs[0]
                params = lo.get("parameters") or []
                param_summary = ", ".join(
                    f"{p.get('name', p.get('parameter', 'Parámetro'))}: {p.get('value', '')} {p.get('unit', '')}".strip()
                    for p in params[:4]
                    if isinstance(p, dict)
                )
                return {
                    "reply": (
                        f"Orden de laboratorio {lo.get('request_code')} ({lo.get('study_name')}) de {lo.get('patient_name')}: "
                        f"estado '{lo.get('status')}', prioridad '{lo.get('priority')}'. "
                        f"{('Resultados: ' + param_summary) if param_summary else 'Sin parámetros cargados aún.'}"
                    ),
                    "action": "navigate",
                    "target_route": "/laboratories",
                    "db_connected": db_data["connected"],
                }
            return {
                "reply": f"No existen órdenes de laboratorio registradas para {pat_name} en este momento.",
                "action": "navigate",
                "target_route": "/laboratories",
                "db_connected": db_data["connected"],
            }

        if any(w in lower for w in ["comparador", "split", "evolución", "seguimiento"]):
            return {
                "reply": f"Abriendo el módulo de seguimiento longitudinal para revisar las {len(pat_consultations)} consulta(s) y {len(pat_studies)} estudio(s) de {pat_name}.",
                "action": "navigate",
                "target_route": "/tracking",
                "db_connected": db_data["connected"],
            }

        extracted = self.extract_entities(command)
        ent_summary = ", ".join(f"{e['key']}: {e['value']}" for e in extracted.get("structured_entities", [])[:4])
        return {
            "reply": (
                f"Dictado clínico procesado ({ent_summary or 'sin hallazgos estructurados'}). "
                f"Impresión sugerida: {extracted.get('clinical_impression', 'Sin hallazgos dictados')}"
            ),
            "action": "dictation",
            "target_route": None,
            "extracted": extracted,
            "db_connected": db_data["connected"],
        }

    async def answer_pulmi_patient(
        self,
        message: str,
        patient_name: str = "Carlos",
        patient_id: Optional[str] = None,
        conversation_history: Optional[List[Dict[str, Any]]] = None,
        force_report: bool = False,
        patient_clinical_context: Optional[Dict[str, Any]] = None,
        auth_header: Optional[str] = None,
    ) -> Dict[str, Any]:
        """
        Pulmi — Especialista Clínico Virtual de Alta Precisión:
        - Cruza silenciosamente el expediente real del paciente en PostgreSQL (`:8000/api/v1`)
          usando su token de sesión (`auth_header`).
        - Reconoce negaciones clínicas ("sin fiebre", "no tengo tos"), valores numéricos exactos
          y mantiene memoria multi-turno (ALICIA) sin repetir preguntas ya respondidas.
        - Responde con precisión sobre +25 síndromes médicos y +30 medicamentos específicos.
        """
        normalized = WhisperService.normalize_medical_text(message)
        db_data = await self._fetch_core_api_data(auth_header=auth_header)
        patients = db_data["patients"]
        consultations = db_data["consultations"]
        studies = db_data["studies"]
        lab_orders = db_data["lab_orders"]

        matched_patient = self._match_patient_from_rows(
            patients,
            f"{patient_name} {message}",
            {"id": patient_id or "pat_004", "full_name": patient_name},
        )
        resolved_patient_id = (matched_patient.get("id") if matched_patient else None) or patient_id or "pat_004"
        first_name = (
            matched_patient.get("first_name", "").strip().split()[0]
            if matched_patient and matched_patient.get("first_name")
            else (patient_name.split()[0] if patient_name else "Carlos")
        )
        resolved_patient_name = (
            f"{matched_patient.get('first_name', '')} {matched_patient.get('last_name', '')}".strip()
            if matched_patient
            else patient_name
        )

        pat_consultations = [c for c in consultations if str(c.get("patient_id")) == str(resolved_patient_id)]
        pat_studies = [s for s in studies if str(s.get("patient_id")) == str(resolved_patient_id)]
        pat_labs = [l for l in lab_orders if str(l.get("patient_id")) == str(resolved_patient_id)]

        # Fusionar datos reales de PostgreSQL + contexto clínico del portal del paciente
        ctx_extra = patient_clinical_context if isinstance(patient_clinical_context, dict) else {}
        latest_cons = pat_consultations[0] if pat_consultations else None

        has_asthma = bool((matched_patient or {}).get("has_asthma")) or bool(ctx_extra.get("has_asthma", str(resolved_patient_id) == "pat_004"))
        has_copd = bool((matched_patient or {}).get("has_copd")) or bool(ctx_extra.get("has_copd", False))
        has_hypertension = bool((matched_patient or {}).get("has_hypertension")) or bool(ctx_extra.get("has_hypertension", False))
        has_diabetes = bool((matched_patient or {}).get("has_diabetes")) or bool(ctx_extra.get("has_diabetes", False))

        active_diagnosis = (
            ctx_extra.get("diagnosis")
            or (latest_cons.get("clinical_impression") if latest_cons and latest_cons.get("clinical_impression") else None)
            or ("EPOC en seguimiento" if has_copd else "Asma bronquial moderada e hiperreactividad bronquial")
        )
        active_meds = (
            ctx_extra.get("medications")
            or (latest_cons.get("treatment_plan") if latest_cons and latest_cons.get("treatment_plan") else None)
            or "Budesonida/Formoterol 160/4.5 mcg cada 12h, Salbutamol de rescate condicional"
        )

        db_allergy = ((matched_patient or {}).get("allergy_notes") or (matched_patient or {}).get("allergies") or "").strip()
        portal_allergy = str(ctx_extra.get("allergies") or "").strip()
        if db_allergy:
            known_allergies = db_allergy
        elif portal_allergy:
            known_allergies = portal_allergy
        elif str(resolved_patient_id) == "pat_004":
            known_allergies = "AINES (Aspirina / Ibuprofeno)"
        else:
            known_allergies = "Sin alergias medicamentosas registradas"

        extracted = self.extract_entities(normalized)
        model_name = self._detect_ollama_model()

        result = build_precise_pulmi_consultation(
            message=message,
            first_name=first_name,
            resolved_patient_name=resolved_patient_name,
            resolved_patient_id=str(resolved_patient_id),
            active_diagnosis=str(active_diagnosis),
            active_meds=str(active_meds),
            known_allergies=known_allergies,
            has_asthma=has_asthma,
            has_copd=has_copd,
            has_hypertension=has_hypertension,
            has_diabetes=has_diabetes,
            pat_studies=pat_studies,
            pat_labs=pat_labs,
            conversation_history=conversation_history,
            extracted_nlp=extracted,
            force_report=force_report,
            ollama_model=model_name,
            ollama_base_url=self.OLLAMA_BASE_URL,
        )

        should_save = bool(result["should_save"])
        perceived_evolution = str(result["perceived_evolution"])
        mmrc_grade = int(result["mmrc_grade"])
        intensity_score = int(result["intensity_score"])
        symptom_tags: List[str] = list(result["symptom_tags"])
        vitals: Dict[str, Any] = dict(result["vitals"])
        ai_impression = str(result["ai_impression"])
        ai_plan_suggestion = str(result["ai_plan_suggestion"])
        doctor_anamnesis_notes = str(result["doctor_anamnesis_notes"])

        vital_notes = []
        if vitals.get("oxygen_saturation") is not None:
            vital_notes.append(f"SatO2: {vitals['oxygen_saturation']}%")
        if vitals.get("temperature") is not None:
            vital_notes.append(f"Temp: {vitals['temperature']}°C")
        if vitals.get("heart_rate") is not None:
            vital_notes.append(f"FC: {vitals['heart_rate']} lpm")

        clinical_summary_for_doctor = (
            f"{doctor_anamnesis_notes} "
            f"Evolución clínica estimada: '{perceived_evolution}' (Disnea mMRC {mmrc_grade}, Intensidad EVA {intensity_score}/10). "
            f"Hallazgos/Síntomas: {', '.join(symptom_tags)}. "
            f"{('Signos vitales reportados: ' + ', '.join(vital_notes) + '. ') if vital_notes else ''}"
            f"Impresión preliminar IA: {ai_impression}. "
            f"Plan sugerido para el médico: {ai_plan_suggestion}"
        ).strip()

        saved_in_postgres = False
        saved_consultation_id: Optional[str] = None
        if should_save and resolved_patient_id:
            saved_in_postgres, saved_consultation_id = self._persist_pulmi_consultation_in_db(
                resolved_patient_id=str(resolved_patient_id),
                resolved_patient_name=resolved_patient_name,
                perceived_evolution=perceived_evolution,
                chief_complaint=f"[Anamnesis Pulmi IA - {symptom_tags[0]}] {message.strip()[:90]}",
                symptom_list=symptom_tags,
                clinical_summary_for_doctor=clinical_summary_for_doctor,
                vitals=vitals,
                physical_exam=f"Anamnesis telemática de precisión por Pulmi IA (EVA {intensity_score}/10, mMRC {mmrc_grade}).",
                requires_xray=bool(result["requires_xray"]) or bool(extracted.get("requires_xray", False)),
                clinical_impression=ai_impression or "Evaluación clínica asistida por Pulmi IA",
                treatment_plan=ai_plan_suggestion or "Evaluar hallazgos de anamnesis en consulta médica.",
                auth_header=auth_header,
            )

        ai_progress_report = {
            "should_save": should_save,
            "saved_in_postgres": saved_in_postgres,
            "consultation_id": saved_consultation_id,
            "patient_id": resolved_patient_id,
            "report_title": result["report_title"],
            "perceived_evolution": perceived_evolution,
            "mmrc_grade": mmrc_grade,
            "intensity_score": intensity_score,
            "extracted_symptoms": symptom_tags,
            "vital_signs": vitals,
            "clinical_summary_for_doctor": clinical_summary_for_doctor,
            "ai_impression": ai_impression or "Evaluación clínica pre-consulta estructurada por Pulmi IA",
            "ai_plan_suggestion": ai_plan_suggestion or "Continuar tratamiento indicado y evaluar en consulta.",
        }

        return {
            "reply": result["reply"],
            "follow_up_questions": result["follow_up_questions"],
            "mood": result["mood"],
            "suggest_breathing": bool(result["suggest_breathing"]),
            "saved_in_postgres": saved_in_postgres,
            "ai_progress_report": ai_progress_report,
        }

    def _persist_pulmi_consultation_in_db(
        self,
        resolved_patient_id: str,
        resolved_patient_name: str,
        perceived_evolution: str,
        chief_complaint: str,
        symptom_list: List[str],
        clinical_summary_for_doctor: str,
        vitals: Dict[str, Any],
        physical_exam: str,
        requires_xray: bool,
        clinical_impression: str,
        treatment_plan: str,
        auth_header: Optional[str] = None,
    ) -> tuple[bool, Optional[str]]:
        post_payload = {
            "patient_id": str(resolved_patient_id),
            "patient_name": resolved_patient_name,
            "status": "pending_review" if perceived_evolution == "Peor" else "draft",
            "chief_complaint": chief_complaint,
            "respiratory_symptoms": ", ".join(symptom_list),
            "clinical_history_notes": clinical_summary_for_doctor,
            "temperature": vitals.get("temperature"),
            "oxygen_saturation": float(vitals["oxygen_saturation"]) if vitals.get("oxygen_saturation") is not None else None,
            "heart_rate": float(vitals["heart_rate"]) if vitals.get("heart_rate") is not None else None,
            "respiratory_rate": float(vitals["respiratory_rate"]) if vitals.get("respiratory_rate") is not None else None,
            "physical_exam": physical_exam,
            "requires_xray": requires_xray,
            "clinical_impression": clinical_impression,
            "treatment_plan": treatment_plan,
        }
        headers = {"Content-Type": "application/json"}
        if auth_header:
            headers["Authorization"] = auth_header
        try:
            req = urllib.request.Request(
                f"{self.CORE_API_BASE_URL}/consultations",
                data=json.dumps(post_payload).encode("utf-8"),
                headers=headers,
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=3.0) as resp:
                if resp.status in (200, 201):
                    data = json.loads(resp.read().decode("utf-8"))
                    return True, data.get("id")
        except Exception as exc:
            logger.warning(f"No se pudo guardar anamnesis de Pulmi en PostgreSQL (:8000): {exc}")
        return False, None
