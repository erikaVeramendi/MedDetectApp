import json
import logging
import os
import re
import urllib.request
from datetime import datetime, timedelta
from typing import Any, Dict, List, Optional

from .ollama_service import OllamaService

logger = logging.getLogger("meddetect.intent_router")

WORD_NUMBERS = {
    "un": 1,
    "uno": 1,
    "una": 1,
    "dos": 2,
    "tres": 3,
    "cuatro": 4,
    "cinco": 5,
    "seis": 6,
    "siete": 7,
    "ocho": 8,
    "nueve": 9,
    "diez": 10,
    "quince": 15,
    "treinta": 30,
}


def _norm(text: str) -> str:
    return (
        (text or "")
        .lower()
        .strip()
        .replace("á", "a")
        .replace("é", "e")
        .replace("í", "i")
        .replace("ó", "o")
        .replace("ú", "u")
    )


def _extract_days(text: str) -> Optional[int]:
    lower = _norm(text)
    m_num = re.search(r"(\d{1,3})\s*dias?", lower)
    if m_num:
        return int(m_num.group(1))
    for word, val in WORD_NUMBERS.items():
        if re.search(rf"\b{word}\s+dias?\b", lower):
            return val
    if "ayer" in lower:
        return 1
    if "hoy" in lower:
        return 0
    if "una semana" in lower or "1 semana" in lower:
        return 7
    if "dos semanas" in lower or "2 semanas" in lower:
        return 14
    return None


def _extract_symptoms_list(text: str) -> List[str]:
    lower = _norm(text)
    found: List[str] = []
    mapping = [
        (["tos con flema", "tos productiva", "flema", "expectoracion"], "Tos productiva"),
        (["tos seca", "tos"], "Tos"),
        (["dolor de garganta", "odinofagia", "ardor de garganta"], "Dolor de garganta"),
        (["falta de aire", "disnea", "ahogo", "cuesta respirar"], "Falta de aire (disnea)"),
        (["fiebre", "calentura", "escalofrios"], "Fiebre / sensación febril"),
        (["silbido", "sibilancias", "pitos en el pecho"], "Sibilancias en el pecho"),
        (["opresion", "pecho apretado", "dolor en el pecho"], "Opresión torácica"),
        (["congestion", "mocos", "rinorrea"], "Congestión nasal"),
        (["cansancio", "fatiga", "decaimiento"], "Fatiga / decaimiento"),
        (["dolor de cabeza", "cefalea"], "Dolor de cabeza"),
    ]
    for triggers, label in mapping:
        for trig in triggers:
            idx = lower.find(trig)
            if idx >= 0:
                prefix = lower[max(0, idx - 16): idx]
                if any(neg in prefix for neg in ("sin ", "no tengo ", "nada de ")):
                    break
                if label not in found:
                    found.append(label)
                break
    return found


def _extract_severity_info(text: str) -> Optional[Dict[str, Any]]:
    lower = _norm(text)
    if any(w in lower for w in ("severa", "severo", "fuerte", "intensa", "intenso", "mucho", "grave", "alta", "8", "9", "10")):
        return {"label": "Severa", "score": 8, "mmrc": 3}
    if any(w in lower for w in ("moderada", "moderado", "regular", "media", "medio", "5", "6", "7")):
        return {"label": "Moderada", "score": 5, "mmrc": 2}
    if any(w in lower for w in ("leve", "poca", "poco", "suave", "ligera", "ligero", "1", "2", "3", "4")):
        return {"label": "Leve", "score": 3, "mmrc": 1}
    return None


class IntentRouterService:
    """
    Orquestador multimodal de intenciones por voz en español para MedDetect Flutter.
    Soporta los perfiles Paciente y Médico con:
      - Comprensión flexible de lenguaje natural en español.
      - Diálogo multi-turno (slot-filling) para registro de síntomas, solicitud de citas,
        búsqueda confirmada de pacientes y dictado de observaciones médicas.
      - Regla estricta de seguridad: NINGUNA acción sensible se ejecuta automáticamente;
        siempre devuelve `requires_confirmation: True` con borrador estructurado.
    """

    CORE_API_BASE_URL = os.environ.get("CORE_API_BASE_URL", "http://127.0.0.1:8000/api/v1").replace("localhost", "127.0.0.1")

    def __init__(self, ollama: OllamaService) -> None:
        self._ollama = ollama

    def _get_json(self, path: str, auth_header: Optional[str]) -> Any:
        headers = {"Accept": "application/json"}
        if auth_header:
            headers["Authorization"] = auth_header
        req = urllib.request.Request(f"{self.CORE_API_BASE_URL}{path}", headers=headers, method="GET")
        with urllib.request.urlopen(req, timeout=3.0) as resp:
            if 200 <= resp.status < 300:
                return json.loads(resp.read().decode("utf-8"))
        return None

    async def interpret(
        self,
        transcript: str,
        role: str,
        current_route: str = "/",
        patient_id: Optional[str] = None,
        active_patient_id: Optional[str] = None,
        dialog_state: Optional[Dict[str, Any]] = None,
        auth_header: Optional[str] = None,
    ) -> Dict[str, Any]:
        raw = (transcript or "").strip()
        norm = _norm(raw)
        state = dict(dialog_state or {})
        active_flow = state.get("active_flow")
        slots = dict(state.get("collected_slots") or {})

        if not norm:
            return {
                "intent_type": "clarification",
                "action": "none",
                "spoken_reply": "No alcancé a escucharte con claridad. ¿Podrías repetir tu instrucción?",
                "requires_confirmation": False,
                "dialog_state": state,
            }

        # 1. REGLA DE SEGURIDAD VITAL: EMERGENCIAS RESPIRATORIAS
        emergency_phrases = [
            "no puedo respirar",
            "me ahogo",
            "asfixia",
            "labios morados",
            "labios azules",
            "dolor opresivo en el pecho",
            "escupo sangre",
            "tos con sangre",
            "desmayo",
        ]
        if any(p in norm for p in emergency_phrases):
            return {
                "intent_type": "emergency",
                "action": "emergency_alert",
                "spoken_reply": (
                    "Atención médica urgente. Los síntomas que describes pueden requerir atención presencial inmediata. "
                    "Por favor acude al servicio de urgencias más cercano o llama al 131 de inmediato."
                ),
                "ui_title": "Alerta de Urgencia Médica",
                "ui_details": [
                    "Acude de inmediato al Servicio de Urgencias más cercano.",
                    "Teléfono de emergencias médicas: 131 / 911.",
                ],
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # 2. CONTROLES GLOBALES DE DIÁLOGO ("cancelar", "confirmar")
        if norm in ("cancelar", "cancela", "anular", "olvidalo", "no guardar", "salir") or "cancelar operacion" in norm:
            return {
                "intent_type": "dialog_control",
                "action": "cancel",
                "spoken_reply": "De acuerdo, he cancelado la operación actual. No se guardó ningún cambio.",
                "requires_confirmation": False,
                "dialog_state": {},
            }

        if norm in ("confirmar", "confirmo", "si confirmo", "si guardar", "guardar", "de acuerdo confirmar"):
            return {
                "intent_type": "dialog_control",
                "action": "confirm",
                "spoken_reply": "Confirmación recibida. Procesando la solicitud autorizada.",
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # 3. CONTINUACIÓN DE FLUJOS MULTI-TURNO ACTIVOS
        if active_flow == "symptom_registration":
            return self._continue_symptom_flow(raw, norm, slots, patient_id or "pat_004")
        if active_flow == "appointment_request":
            return self._continue_appointment_flow(raw, norm, slots, patient_id or "pat_004")
        if active_flow == "doctor_observation":
            return self._continue_doctor_observation_flow(raw, slots, active_patient_id)
        if active_flow == "patient_lookup_confirm":
            if norm in ("si", "abrila", "abrir", "abrir ficha", "claro", "por supuesto", "adelante"):
                target_pid = slots.get("matched_patient_id")
                target_name = slots.get("matched_patient_name", "el paciente")
                return {
                    "intent_type": "navigation",
                    "action": "open_patient_detail",
                    "target_route": f"/patients/{target_pid}",
                    "active_patient_id": target_pid,
                    "spoken_reply": (
                        f"Abriendo la ficha clínica de {target_name}. Tienes acceso a su historial clínico, "
                        "estudios y últimos registros de síntomas. ¿Qué deseas consultar?"
                    ),
                    "requires_confirmation": False,
                    "dialog_state": {},
                }
            if norm in ("no", "ahora no"):
                return {
                    "intent_type": "dialog_control",
                    "action": "cancel",
                    "spoken_reply": "Entendido, permanecemos en la pantalla actual.",
                    "requires_confirmation": False,
                    "dialog_state": {},
                }

        # 4. NAVEGACIÓN TRANSVERSAL COMÚN ("volver atrás")
        if any(p in norm for p in ("volver atras", "pantalla anterior", "regresar", "ir atras", "volver")):
            return {
                "intent_type": "navigation",
                "action": "go_back",
                "spoken_reply": "Volviendo a la pantalla anterior.",
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # 5. ENRUTAMIENTO POR ROL AUTENTICADO
        if role == "patient":
            return await self._handle_patient_intent(raw, norm, patient_id or "pat_004", auth_header)
        return await self._handle_doctor_intent(raw, norm, active_patient_id, auth_header)

    # =========================================================================
    # FLUJO ROL PACIENTE
    # =========================================================================
    async def _handle_patient_intent(
        self,
        raw: str,
        norm: str,
        patient_id: str,
        auth_header: Optional[str],
    ) -> Dict[str, Any]:
        # A. Acciones directas con confirmación: Marcar notificaciones como leídas
        if "marcar" in norm and "notificacion" in norm and "leid" in norm:
            return {
                "intent_type": "pending_confirmation",
                "action": "mark_notifications_read",
                "target_route": "/patient/notifications",
                "spoken_reply": "Voy a marcar todas tus notificaciones pendientes como leídas. ¿Confirmas?",
                "requires_confirmation": True,
                "dialog_state": {},
                "draft_action": {
                    "operation": "mark_notifications_read",
                    "title": "Marcar notificaciones como leídas",
                    "summary_fields": {"Acción": "Marcar todos los avisos pendientes como leídos"},
                    "payload": {},
                },
            }

        # B. Navegación explícita del Paciente
        nav_verbs = ("ir a", "abrir", "abre", "mostrar", "muestrame", "ver", "llevame a")
        has_nav = any(v in norm for v in nav_verbs)

        if any(p in norm for p in ("ir al inicio", "abrir inicio", "pantalla principal", "volver al inicio")):
            return {
                "intent_type": "navigation",
                "action": "navigate",
                "target_route": "/patient/home",
                "spoken_reply": "Abriendo tu pantalla de inicio.",
                "requires_confirmation": False,
                "dialog_state": {},
            }
        if has_nav and any(w in norm for w in ("mi perfil", "perfil", "mis datos")):
            return {
                "intent_type": "navigation",
                "action": "navigate",
                "target_route": "/patient/profile",
                "spoken_reply": "Abriendo tu perfil y preferencias de accesibilidad.",
                "requires_confirmation": False,
                "dialog_state": {},
            }
        if has_nav and any(w in norm for w in ("centro de salud", "centros de salud", "establecimiento", "hospitales", "urgencia cercana")):
            return {
                "intent_type": "navigation",
                "action": "navigate",
                "target_route": "/patient/centers",
                "spoken_reply": "Mostrando los establecimientos de salud y servicios de atención respiratoria.",
                "requires_confirmation": False,
                "dialog_state": {},
            }
        if any(p in norm for p in ("buscar un centro de salud", "centros de salud", "establecimientos de salud")):
            return {
                "intent_type": "navigation",
                "action": "navigate",
                "target_route": "/patient/centers",
                "spoken_reply": "Aquí tienes el directorio de centros de salud y urgencias respiratorias.",
                "requires_confirmation": False,
                "dialog_state": {},
            }
        if has_nav and any(w in norm for w in ("historial medico", "mi salud", "antecedentes", "medicamentos")):
            return {
                "intent_type": "navigation",
                "action": "navigate",
                "target_route": "/patient/health",
                "spoken_reply": "Abriendo tu historial médico autorizado y plan terapéutico.",
                "requires_confirmation": False,
                "dialog_state": {},
            }
        if has_nav and "documento" in norm:
            return {
                "intent_type": "navigation",
                "action": "navigate",
                "target_route": "/patient/documents",
                "spoken_reply": "Abriendo tus documentos e informes médicos.",
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # C. Solicitud de cita por voz (Multi-turno con confirmación)
        if any(p in norm for p in ("solicitar una cita", "pedir una cita", "agendar una cita", "quiero una cita", "solicitar cita", "nueva cita")):
            return self._continue_appointment_flow(raw, norm, {}, patient_id)

        # D. Consultas de Citas ("¿Cuándo es mi próxima cita?", "Ir a mis citas")
        if "cita" in norm or "agenda" in norm:
            appts = []
            try:
                appts = self._get_json(f"/appointments?patient_id={patient_id}&upcoming_only=true", auth_header) or []
            except Exception:
                appts = []
            if appts:
                nxt = appts[0]
                dt_str = str(nxt.get("scheduled_at", ""))[:16].replace("T", " a las ")
                reply = (
                    f"Tu próxima cita es el {dt_str} con {nxt.get('doctor_name', 'tu médico tratante')} "
                    f"en {nxt.get('institution', 'el Policlínico de Tórax')}, por motivo: {nxt.get('reason', 'control respiratorio')}."
                )
            else:
                reply = "No tienes citas próximas agendadas en este momento. Si deseas, puedes decir 'Quiero solicitar una cita'."
            return {
                "intent_type": "query",
                "action": "query_appointments",
                "target_route": "/patient/appointments",
                "spoken_reply": reply,
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # E. Consultas de Notificaciones ("¿Tengo notificaciones pendientes?", "Mostrar mis notificaciones")
        if "notificacion" in norm or "avisos" in norm:
            notifs = []
            try:
                notifs = self._get_json("/notifications?unread_only=true", auth_header) or []
            except Exception:
                notifs = []
            if notifs:
                titles = "; ".join(n.get("title", "") for n in notifs[:2])
                reply = f"Tienes {len(notifs)} notificación(es) pendiente(s): {titles}."
            else:
                reply = "No tienes notificaciones pendientes por leer."
            return {
                "intent_type": "query",
                "action": "query_notifications",
                "target_route": "/patient/notifications",
                "spoken_reply": reply,
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # F. Registro de Síntomas por Voz (Ejemplo exacto de requisitos: multi-turno + confirmación)
        extracted_syms = _extract_symptoms_list(raw)
        is_symptom_trigger = (
            any(p in norm for p in ("registrar mis sintomas", "registrar sintomas", "anotar mis sintomas", "agregar sintomas"))
            or (
                bool(extracted_syms)
                and any(v in norm for v in ("tengo ", "siento ", "registra ", "presento ", "desde hace "))
                and "?" not in raw
            )
        )
        if is_symptom_trigger:
            return self._continue_symptom_flow(raw, norm, {}, patient_id)

        # G. Consulta de Últimos Síntomas / Evolución
        if any(p in norm for p in ("ultimos sintomas", "mis sintomas", "mi evolucion", "como va mi evolucion", "evolucion de mis sintomas")):
            logs = []
            try:
                logs = self._get_json(f"/portal/patient/{patient_id}/symptom-logs", auth_header) or []
            except Exception:
                logs = []
            if logs:
                latest = logs[0]
                reply = (
                    f"En tu último registro reportaste evolución '{latest.get('perceived_evolution', 'Estable')}', "
                    f"tos {latest.get('cough_level', 'Leve')}, disnea grado mMRC {latest.get('dyspnea_mmrc', 1)} "
                    f"e intensidad {latest.get('intensity_score', 3)} sobre 10."
                )
            else:
                reply = "Aún no tienes registros recientes de síntomas. Puedes decir 'Quiero registrar mis síntomas'."
            return {
                "intent_type": "query",
                "action": "query_evolution",
                "target_route": "/patient/evolution",
                "spoken_reply": reply,
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # H. Consulta del Resultado del Último Estudio
        if any(w in norm for w in ("ultimo estudio", "mis estudios", "radiografia", "espirometria", "resultado")):
            summary = {}
            try:
                summary = self._get_json(f"/portal/patient/{patient_id}/summary", auth_header) or {}
            except Exception:
                summary = {}
            studies = summary.get("image_studies") or []
            if studies:
                st = studies[0]
                validated = st.get("doctor_validation_status") == "validated"
                notes = st.get("doctor_convalidation_notes") or st.get("primary_suspected_pathology") or "En revisión médica"
                reply = (
                    f"Tu último estudio registrado es {st.get('file_name', 'Radiografía de Tórax')} ({st.get('projection', 'PA')}). "
                    + (f"Informe validado por tu médico: {notes}." if validated else f"Hallazgo preliminar en revisión médica: {notes}.")
                )
            else:
                reply = "Abriendo la sección Mis estudios para que revises tus informes médicos publicados."
            return {
                "intent_type": "query",
                "action": "query_studies",
                "target_route": "/patient/studies",
                "spoken_reply": reply,
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # I. Información Educativa Respiratoria
        if any(w in norm for w in ("informacion sobre", "educacion", "que es el asma", "que es epoc", "como usar el inhalador", "inhalador", "enfermedades respiratorias")):
            topic_q = "asma" if "asma" in norm else ("epoc" if "epoc" in norm else ("inhalador" if "inhalador" in norm else ""))
            edu = []
            try:
                edu = self._get_json(f"/catalog/respiratory-education?query={topic_q}", auth_header) or []
            except Exception:
                edu = []
            first = edu[0] if edu else None
            reply = (
                f"{first['title']}: {first['summary']}"
                if first
                else "Abriendo la guía educativa sobre cuidado respiratorio y uso de inhaladores."
            )
            return {
                "intent_type": "query",
                "action": "query_education",
                "target_route": "/patient/centers",
                "spoken_reply": reply,
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # J. Consulta conversacional clínica general con Pulmi
        pulmi = await self._ollama.answer_pulmi_patient(
            raw,
            "Paciente",
            patient_id=patient_id,
            auth_header=auth_header,
        )
        clean_reply = re.sub(r"[*•]+", "", str(pulmi.get("reply") or "")).strip()
        if not clean_reply:
            clean_reply = "No logré comprender del todo tu solicitud. Puedes pedirme ver tus citas, registrar síntomas, revisar estudios o abrir notificaciones."
        return {
            "intent_type": "query",
            "action": "pulmi_consultation",
            "spoken_reply": clean_reply,
            "requires_confirmation": False,
            "dialog_state": {},
        }

    def _continue_symptom_flow(
        self, raw: str, norm: str, slots: Dict[str, Any], patient_id: str
    ) -> Dict[str, Any]:
        new_syms = _extract_symptoms_list(raw)
        existing_syms = list(slots.get("symptoms") or [])
        for s in new_syms:
            if s not in existing_syms:
                existing_syms.append(s)
        slots["symptoms"] = existing_syms

        days = _extract_days(raw)
        if days is not None:
            slots["days"] = days

        sev = _extract_severity_info(raw)
        if sev is not None:
            slots["severity_label"] = sev["label"]
            slots["intensity_score"] = sev["score"]
            slots["dyspnea_mmrc"] = sev["mmrc"]

        if "fiebre" in norm and "sin fiebre" not in norm and "no tengo fiebre" not in norm:
            slots["fever_present"] = True

        # Paso 1: Si aún no dijo qué síntomas tiene
        if not slots.get("symptoms"):
            return {
                "intent_type": "slot_filling",
                "action": "ask_symptoms",
                "target_route": "/patient/evolution",
                "spoken_reply": "Claro. ¿Qué síntomas tienes actualmente y desde hace cuántos días?",
                "requires_confirmation": False,
                "dialog_state": {
                    "active_flow": "symptom_registration",
                    "collected_slots": slots,
                },
            }

        # Paso 2: Si ya dijo síntomas pero falta intensidad
        if not slots.get("severity_label"):
            syms_text = ", ".join(slots["symptoms"])
            days_val = slots.get("days")
            days_phrase = f" desde hace {days_val} día(s)" if days_val is not None else ""
            return {
                "intent_type": "slot_filling",
                "action": "ask_symptom_severity",
                "target_route": "/patient/evolution",
                "spoken_reply": (
                    f"Entendí que tienes {syms_text}{days_phrase}. "
                    "¿Quieres indicar la intensidad de los síntomas: leve, moderada o severa?"
                ),
                "requires_confirmation": False,
                "dialog_state": {
                    "active_flow": "symptom_registration",
                    "collected_slots": slots,
                },
            }

        # Paso 3: Todos los datos listos -> Presentar Resumen para Confirmación Explícita
        syms_text = ", ".join(slots["symptoms"])
        days_val = slots.get("days")
        days_str = f"{days_val} día(s)" if days_val is not None else "Reciente"
        sev_label = slots["severity_label"]
        score = int(slots.get("intensity_score", 4))
        mmrc = int(slots.get("dyspnea_mmrc", 1))
        fever = bool(slots.get("fever_present", False))
        evolution = "Peor" if score >= 7 else ("Estable" if score <= 4 else "En observación")
        notes = f"Síntomas reportados por voz: {syms_text} ({days_str}). Intensidad: {sev_label}."

        return {
            "intent_type": "pending_confirmation",
            "action": "confirm_symptom_log",
            "target_route": "/patient/evolution",
            "spoken_reply": (
                f"Estos son los datos que voy a registrar: {syms_text}, evolución de {days_str} "
                f"con intensidad {sev_label.lower()}. ¿Confirmas el registro?"
            ),
            "requires_confirmation": True,
            "dialog_state": {},
            "draft_action": {
                "operation": "create_symptom_log",
                "title": "Confirmar Registro Clínico de Síntomas",
                "patient_id": patient_id,
                "summary_fields": {
                    "Síntomas": syms_text,
                    "Duración": days_str,
                    "Intensidad": f"{sev_label} ({score}/10)",
                    "Disnea estimada": f"Grado mMRC {mmrc}",
                    "Fiebre": "Sí" if fever else "No reportada",
                },
                "payload": {
                    "symptoms": slots["symptoms"],
                    "dyspnea_mmrc": mmrc,
                    "mmrc_grade": mmrc,
                    "intensity_score": score,
                    "cough_level": sev_label if any("tos" in s.lower() for s in slots["symptoms"]) else "Leve",
                    "fever_present": fever,
                    "perceived_evolution": evolution,
                    "notes": notes,
                    "observations": notes,
                    "source": "mobile_voice_confirmed",
                },
            },
        }

    def _continue_appointment_flow(
        self, raw: str, norm: str, slots: Dict[str, Any], patient_id: str
    ) -> Dict[str, Any]:
        # Extraer motivo si viene en la frase
        generic_triggers = ("solicitar una cita", "pedir una cita", "agendar una cita", "quiero una cita", "solicitar cita", "nueva cita")
        cleaned_reason = raw
        for g in generic_triggers:
            if _norm(cleaned_reason) == g:
                cleaned_reason = ""
                break
        if cleaned_reason and not slots.get("reason"):
            slots["reason"] = cleaned_reason.strip()

        # Extraer preferencia temporal básica
        days_ahead = _extract_days(raw)
        if "manana" in norm:
            slots["days_offset"] = 1
        elif "proxima semana" in norm or "siguiente semana" in norm:
            slots["days_offset"] = 7
        elif days_ahead is not None and days_ahead > 0:
            slots["days_offset"] = days_ahead

        if not slots.get("reason"):
            return {
                "intent_type": "slot_filling",
                "action": "ask_appointment_reason",
                "target_route": "/patient/appointments",
                "spoken_reply": "Con gusto. ¿Cuál es el motivo de la cita y para cuándo te gustaría solicitarla?",
                "requires_confirmation": False,
                "dialog_state": {
                    "active_flow": "appointment_request",
                    "collected_slots": slots,
                },
            }

        offset = int(slots.get("days_offset", 3))
        target_dt = (datetime.utcnow() + timedelta(days=offset)).replace(hour=10, minute=30, second=0, microsecond=0)
        modality = "Telemedicina" if "telemedicina" in norm or "virtual" in norm else "Presencial"

        return {
            "intent_type": "pending_confirmation",
            "action": "confirm_appointment_request",
            "target_route": "/patient/appointments",
            "spoken_reply": (
                f"Preparé tu solicitud de cita {modality.lower()} por '{slots['reason']}' "
                f"para el {target_dt.strftime('%d/%m/%Y a las %H:%M')}. ¿Confirmas el envío?"
            ),
            "requires_confirmation": True,
            "dialog_state": {},
            "draft_action": {
                "operation": "create_appointment",
                "title": "Confirmar Solicitud de Cita Médica",
                "patient_id": patient_id,
                "summary_fields": {
                    "Especialidad": "Neumología y Patologías Respiratorias",
                    "Médico": "Dra. Camila Valenzuela",
                    "Fecha sugerida": target_dt.strftime("%d/%m/%Y %H:%M"),
                    "Modalidad": modality,
                    "Motivo": slots["reason"],
                },
                "payload": {
                    "patient_id": patient_id,
                    "scheduled_at": target_dt.isoformat(),
                    "reason": slots["reason"],
                    "modality": modality,
                    "channel": "mobile_voice_confirmed",
                },
            },
        }

    # =========================================================================
    # FLUJO ROL MÉDICO
    # =========================================================================
    async def _handle_doctor_intent(
        self,
        raw: str,
        norm: str,
        active_patient_id: Optional[str],
        auth_header: Optional[str],
    ) -> Dict[str, Any]:
        # A. Navegación transversal del Médico
        if any(p in norm for p in ("ir al inicio", "abrir dashboard", "panel clinico", "inicio")):
            return {
                "intent_type": "navigation",
                "action": "navigate",
                "target_route": "/dashboard",
                "spoken_reply": "Abriendo el panel clínico principal.",
                "requires_confirmation": False,
                "dialog_state": {},
            }
        if any(p in norm for p in ("ir a mis pacientes", "lista de pacientes", "ver pacientes", "abrir pacientes")):
            return {
                "intent_type": "navigation",
                "action": "navigate",
                "target_route": "/patients",
                "spoken_reply": "Mostrando tu lista de pacientes registrados.",
                "requires_confirmation": False,
                "dialog_state": {},
            }
        if any(p in norm for p in ("abrir estudios", "radiografias", "analisis ia", "grad cam")):
            return {
                "intent_type": "navigation",
                "action": "navigate",
                "target_route": "/ai-analysis",
                "spoken_reply": "Abriendo el visor de análisis radiológico e inteligencia artificial.",
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # B. Agenda y Citas del Médico ("Abrir la agenda", "¿Qué citas tengo esta semana?")
        if "agenda" in norm or "cita" in norm:
            appts = []
            try:
                appts = self._get_json("/appointments?upcoming_only=true", auth_header) or []
            except Exception:
                appts = []
            if appts:
                preview = "; ".join(
                    f"{a.get('patient_name')} ({str(a.get('scheduled_at', ''))[:10]})"
                    for a in appts[:3]
                )
                reply = f"Tienes {len(appts)} cita(s) programada(s) en agenda: {preview}."
            else:
                reply = "No hay citas pendientes registradas para los próximos días."
            return {
                "intent_type": "query",
                "action": "query_doctor_agenda",
                "target_route": "/doctor/agenda",
                "spoken_reply": reply,
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # C. Alertas pendientes del Médico
        if "alerta" in norm or "critico" in norm or "pendiente" in norm:
            patients = []
            studies = []
            try:
                patients = self._get_json("/patients", auth_header) or []
                studies = self._get_json("/studies", auth_header) or []
            except Exception:
                pass
            crit = [
                f"{p.get('first_name', '')} {p.get('last_name', '')}".strip()
                for p in patients
                if any(w in str(p.get("tracking_status", "")).lower() for w in ("alerta", "critic", "vigilancia", "urgencia"))
            ]
            pend_rx = [s for s in studies if str(s.get("doctor_validation_status", "")).lower() == "pending"]
            reply = (
                f"Tienes {len(crit)} paciente(s) con alerta activa"
                + (f" ({', '.join(crit[:3])})" if crit else "")
                + f" y {len(pend_rx)} estudio(s) de IA pendientes de convalidación médica."
            )
            return {
                "intent_type": "query",
                "action": "query_alerts",
                "target_route": "/alerts-reports",
                "spoken_reply": reply,
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # D. Registrar observación clínica mediante dictado (con confirmación explícita)
        if any(p in norm for p in ("agregar una observacion", "agrega una observacion", "registrar observacion", "dictar observacion", "nueva observacion")):
            return {
                "intent_type": "slot_filling",
                "action": "prompt_doctor_dictation",
                "target_route": "/consultation/live",
                "spoken_reply": "Puedes dictar la observación clínica ahora. Te mostraré la transcripción estructurada para que la revises y confirmes antes de guardarla.",
                "requires_confirmation": False,
                "dialog_state": {
                    "active_flow": "doctor_observation",
                    "collected_slots": {"patient_id": active_patient_id},
                },
            }

        # E. Buscar paciente por nombre ("Busca a María Pérez" / "Busca a Rosa Fuentes")
        if any(p in norm for p in ("busca a ", "buscar a ", "buscar paciente", "busca al paciente", "ficha de ")):
            patients = []
            try:
                patients = self._get_json("/patients", auth_header) or []
            except Exception:
                patients = []
            matched = None
            for p in patients:
                full = f"{p.get('first_name', '')} {p.get('last_name', '')}".strip()
                full_norm = _norm(full)
                parts = [w for w in full_norm.split() if len(w) >= 3]
                if full_norm in norm or any(part in norm for part in parts):
                    matched = p
                    break
            if matched:
                m_name = f"{matched.get('first_name', '')} {matched.get('last_name', '')}".strip()
                return {
                    "intent_type": "slot_filling",
                    "action": "confirm_open_patient",
                    "spoken_reply": f"Encontré al paciente {m_name} (ficha {matched.get('medical_record_number')}). ¿Deseas abrir su ficha clínica?",
                    "requires_confirmation": False,
                    "dialog_state": {
                        "active_flow": "patient_lookup_confirm",
                        "collected_slots": {
                            "matched_patient_id": matched.get("id"),
                            "matched_patient_name": m_name,
                        },
                    },
                }
            return {
                "intent_type": "clarification",
                "action": "patient_not_found",
                "target_route": "/patients",
                "spoken_reply": "No encontré un paciente con ese nombre en la base de datos. Te muestro el padrón de pacientes para que puedas verificarlo.",
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # F. Consultar evolución de un paciente (ej. últimos 30 días)
        if "evolucion" in norm or "ultimos sintomas" in norm or "ultimos treinta dias" in norm or "30 dias" in norm:
            pid = active_patient_id or "pat_004"
            logs = []
            pat_detail = {}
            try:
                pat_detail = self._get_json(f"/patients/{pid}", auth_header) or {}
                logs = self._get_json(f"/portal/patient/{pid}/symptom-logs", auth_header) or []
            except Exception:
                pass
            pname = f"{pat_detail.get('first_name', '')} {pat_detail.get('last_name', '')}".strip() or "el paciente activo"
            if logs:
                latest = logs[0]
                reply = (
                    f"Evolución reciente de {pname}: cuenta con {len(logs)} registro(s) sintomáticos. "
                    f"Último estado: '{latest.get('perceived_evolution')}', disnea mMRC {latest.get('dyspnea_mmrc')}, "
                    f"intensidad {latest.get('intensity_score')}/10 y tos {latest.get('cough_level')}."
                )
            else:
                reply = f"Mostrando la evolución longitudinal de {pname}. Estado actual: {pat_detail.get('tracking_status', 'En seguimiento')}."
            return {
                "intent_type": "query",
                "action": "query_patient_evolution",
                "target_route": f"/patients/{pid}",
                "spoken_reply": reply,
                "requires_confirmation": False,
                "dialog_state": {},
            }

        # G. Respaldo con el asistente clínico del médico en OllamaService (:8002)
        doc_ans = await self._ollama.answer_doctor_command(
            raw,
            patient_context={"id": active_patient_id} if active_patient_id else None,
            auth_header=auth_header,
        )
        return {
            "intent_type": "query",
            "action": doc_ans.get("action", "doctor_query"),
            "target_route": doc_ans.get("target_route"),
            "spoken_reply": doc_ans.get("reply", "No comprendí la instrucción clínica. ¿Desea repetirla o dictar una observación?"),
            "requires_confirmation": False,
            "dialog_state": {},
        }

    def _continue_doctor_observation_flow(
        self, raw: str, slots: Dict[str, Any], active_patient_id: Optional[str]
    ) -> Dict[str, Any]:
        pid = slots.get("patient_id") or active_patient_id or "pat_001"
        structured = self._ollama.extract_entities(raw)
        vitals = structured.get("vital_signs") or {}
        impression = structured.get("clinical_impression") or "Observación clínica evolutiva"
        plan = structured.get("treatment_plan") or "Continuar seguimiento clínico"

        return {
            "intent_type": "pending_confirmation",
            "action": "confirm_doctor_observation",
            "target_route": "/consultation/live",
            "spoken_reply": (
                "He transcrito y estructurado tu observación clínica. "
                "Por favor revisa el texto en pantalla y confirma si deseas guardarla en la ficha del paciente."
            ),
            "requires_confirmation": True,
            "dialog_state": {},
            "draft_action": {
                "operation": "save_doctor_observation",
                "title": "Confirmar Observación Clínica Médica",
                "patient_id": pid,
                "summary_fields": {
                    "Texto dictado": raw,
                    "Impresión sugerida": impression,
                    "SatO2 / Temp": f"{vitals.get('oxygen_saturation') or '--'}% / {vitals.get('temperature') or '--'} °C",
                },
                "payload": {
                    "patient_id": pid,
                    "status": "finalized",
                    "chief_complaint": structured.get("chief_complaint") or raw,
                    "clinical_history_notes": raw,
                    "physical_exam": structured.get("physical_exam"),
                    "temperature": vitals.get("temperature"),
                    "oxygen_saturation": vitals.get("oxygen_saturation"),
                    "heart_rate": vitals.get("heart_rate"),
                    "respiratory_rate": vitals.get("respiratory_rate"),
                    "clinical_impression": impression,
                    "treatment_plan": plan,
                    "requires_xray": bool(structured.get("requires_xray", False)),
                    "is_confirmed_by_doctor": True,
                },
            },
        }
