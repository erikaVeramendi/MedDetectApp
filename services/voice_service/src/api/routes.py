from typing import Optional, Dict, Any
from fastapi import APIRouter, UploadFile, File, Body, Request
from ..services.whisper_service import WhisperService
from ..services.ollama_service import OllamaService
from ..services.intent_router_service import IntentRouterService

router = APIRouter()
whisper = WhisperService()
ollama = OllamaService()
intent_router = IntentRouterService(ollama)


@router.post("/transcribe")
async def transcribe_audio(file: UploadFile = File(...)):
    """
    Transcribe audio clínico (Whisper local si está instalado; de lo contrario informa
    transparentemente `engine: "browser_web_speech_required"` con texto vacío `""`).
    """
    audio_content = await file.read()
    asr_result = whisper.transcribe(audio_content)
    transcription = asr_result["transcription"]
    structured = ollama.extract_entities(transcription)
    return {
        "transcription": transcription,
        "language": asr_result["language"],
        "confidence": asr_result["confidence"],
        "engine": asr_result["engine"],
        "status": asr_result.get("status", "browser_web_speech_required"),
        "structured": structured,
    }


@router.post("/structure")
def structure_note(payload: Dict[str, Any] = Body(...)):
    """
    Recibe texto dictado o escrito por el médico y extrae síntomas, signos vitales,
    días de evolución, auscultación, clasificación CIE-10 (13 clases), impresión clínica y plan.
    """
    text = payload.get("text", "")
    return ollama.extract_entities(text)


@router.post("/doctor-assistant")
async def doctor_voice_assistant(request: Request, payload: Dict[str, Any] = Body(...)):
    """
    Procesa un comando o pregunta por voz del médico consultando datos reales en `:8000/api/v1`.
    """
    command = payload.get("command", "")
    patient_context: Optional[Dict[str, Any]] = payload.get("patient_context")
    auth_header = request.headers.get("authorization")
    return await ollama.answer_doctor_command(command, patient_context, auth_header=auth_header)


@router.post("/pulmi-assistant")
async def pulmi_patient_assistant(request: Request, payload: Dict[str, Any] = Body(...)):
    """
    Procesa mensajes o consultas médicas del paciente hacia Pulmi con razonamiento clínico de alta precisión:
    - Cruza silenciosamente su historial real en `:8000/api/v1` (diagnósticos, medicación activa, alergias, estudios).
    - Reconoce negaciones clínicas ("sin fiebre", "no tengo tos"), valores numéricos exactos (SatO2, Temp, PA, EVA)
      y memoria conversacional multi-turno (nunca repite preguntas ya respondidas).
    - Responde con precisión sobre +25 síndromes clínicos y +30 fármacos específicos.
    - Guarda informes clínicos SOAP en PostgreSQL cuando corresponde.
    """
    message = payload.get("message", "")
    patient_name = payload.get("patient_name", "Carlos")
    patient_id = payload.get("patient_id")
    conversation_history = payload.get("conversation_history")
    force_report = bool(payload.get("force_report", False))
    patient_clinical_context = payload.get("patient_clinical_context")
    auth_header = request.headers.get("authorization")
    return await ollama.answer_pulmi_patient(
        message,
        patient_name,
        patient_id=patient_id,
        conversation_history=conversation_history,
        force_report=force_report,
        patient_clinical_context=patient_clinical_context,
        auth_header=auth_header,
    )


@router.post("/command-intent")
async def interpret_voice_command(request: Request, payload: Dict[str, Any] = Body(...)):
    """
    Orquestador multimodal de comandos por voz en español para MedDetect Flutter (Paciente y Médico).
    Interpreta navegación, consultas autorizadas y flujos multi-turno exigiendo confirmación explícita
    antes de cualquier escritura sensible.
    """
    auth_header = request.headers.get("authorization")
    return await intent_router.interpret(
        transcript=str(payload.get("transcript") or payload.get("command") or ""),
        role=str(payload.get("role") or "patient"),
        current_route=str(payload.get("current_route") or "/"),
        patient_id=payload.get("patient_id"),
        active_patient_id=payload.get("active_patient_id"),
        dialog_state=payload.get("dialog_state"),
        auth_header=auth_header,
    )


@router.get("/model-metrics")
def get_trained_model_metrics():
    """
    Devuelve las métricas científicas de validación del modelo entrenado de 13 clases CIE-10
    (Accuracy, 5-Fold Cross-Validation, Precision, Recall, F1-Score y Matriz de Confusión 13x13).
    """
    return ollama.get_model_metrics()


@router.post("/train-model")
def trigger_model_retraining():
    """
    Ejecuta en tiempo real el pipeline supervisado de entrenamiento y validación
    sobre los 260 casos clínicos (13 clases CIE-10) y actualiza los pesos en memoria.
    """
    return ollama.reload_trained_classifier()
