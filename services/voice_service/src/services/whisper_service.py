import logging
import os
import re
import tempfile
from typing import Dict, Any, Optional

logger = logging.getLogger("meddetect.whisper")


class WhisperService:
    """
    Servicio profesional de transcripción clínica de voz a texto (ASR).
    - Soporta transcripción real con faster-whisper / openai-whisper si el modelo local está instalado.
    - Si faster-whisper / whisper no están instalados en el servidor, devuelve estado transparente
      `engine: "browser_web_speech_required"` y texto vacío `""` (sin textos clínicos inventados).
    - Incluye post-procesamiento de normalización fonética médica en español (SatO2, EPOC, mMRC, etc.).
    """

    MEDICAL_NORMALIZATIONS = [
        (r"\bsat\s*o\s*dos\b", "SatO2"),
        (r"\bsaturaci[oó]n\s+de\s+ox[ií]geno\s+en\b", "SatO2"),
        (r"\be\s*p\s*o\s*c\b", "EPOC"),
        (r"\bt\s*e\s*p\b", "TEP"),
        (r"\bp\s*c\s*r\b", "PCR"),
        (r"\bm\s*m\s*r\s*c\b", "mMRC"),
        (r"\blatidos\s+por\s+minuto\b", "lpm"),
        (r"\brespiraciones\s+por\s+minuto\b", "rpm"),
        (r"\bgrados\s+cent[ií]grados\b", "°C"),
        (r"\bgrados\b", "°C"),
        (r"\bpor\s+ciento\b", "%"),
    ]

    def __init__(self, model_size: str = "base"):
        self.model_size = model_size
        self._model = None
        self._engine_name = "browser_web_speech_required"
        self._try_load_local_whisper()

    def _try_load_local_whisper(self) -> None:
        try:
            from faster_whisper import WhisperModel  # type: ignore

            self._model = WhisperModel(self.model_size, device="cpu", compute_type="int8")
            self._engine_name = f"faster-whisper-{self.model_size}"
            logger.info(f"Motor faster-whisper ({self.model_size}) cargado exitosamente.")
            return
        except Exception:
            pass

        try:
            import whisper  # type: ignore

            self._model = whisper.load_model(self.model_size)
            self._engine_name = f"openai-whisper-{self.model_size}"
            logger.info(f"Motor openai-whisper ({self.model_size}) cargado exitosamente.")
        except Exception:
            self._model = None
            self._engine_name = "browser_web_speech_required"
            logger.info(
                "Whisper local no instalado en entorno Python; "
                "se requiere reconocimiento Web Speech del navegador o texto en /structure."
            )

    @classmethod
    def normalize_medical_text(cls, text: str) -> str:
        if not text or not text.strip():
            return ""
        cleaned = text.strip()
        for pattern, replacement in cls.MEDICAL_NORMALIZATIONS:
            cleaned = re.sub(pattern, replacement, cleaned, flags=re.IGNORECASE)
        if cleaned and cleaned[0].islower():
            cleaned = cleaned[0].upper() + cleaned[1:]
        return cleaned

    def transcribe(self, audio_bytes: bytes, prompt_hint: Optional[str] = None) -> Dict[str, Any]:
        """
        Transcribe bytes de audio (WAV/WebM/MP3/OGG) usando faster-whisper / openai-whisper si está disponible.
        Si no hay motor ASR local instalado o el audio está vacío, devuelve `engine: "browser_web_speech_required"`
        y `transcription: ""` sin inventar ningún dictado clínico.
        """
        if self._model is not None and audio_bytes and len(audio_bytes) > 128:
            tmp_path = None
            try:
                with tempfile.NamedTemporaryFile(delete=False, suffix=".webm") as tmp:
                    tmp.write(audio_bytes)
                    tmp_path = tmp.name

                if self._engine_name.startswith("faster-whisper"):
                    segments, info = self._model.transcribe(
                        tmp_path,
                        language="es",
                        initial_prompt=(
                            "Consulta médica respiratoria en español: SatO2, EPOC, disnea, "
                            "crepitaciones, sibilancias, murmullo vesicular, hemoptisis, Amoxicilina."
                        ),
                    )
                    raw_text = " ".join(seg.text.strip() for seg in segments)
                    confidence = round(float(getattr(info, "language_probability", 0.95)), 3)
                else:
                    res = self._model.transcribe(tmp_path, language="es")
                    raw_text = res.get("text", "").strip()
                    confidence = 0.95

                normalized = self.normalize_medical_text(raw_text)
                return {
                    "transcription": normalized,
                    "language": "es",
                    "confidence": confidence if normalized else 0.0,
                    "engine": self._engine_name,
                    "status": "transcribed" if normalized else "empty_audio",
                }
            except Exception as exc:
                logger.warning(f"Fallo en decodificación de audio local: {exc}")
            finally:
                if tmp_path and os.path.exists(tmp_path):
                    try:
                        os.remove(tmp_path)
                    except OSError:
                        pass

        return {
            "transcription": "",
            "language": "es",
            "confidence": 0.0,
            "engine": "browser_web_speech_required",
            "status": "browser_web_speech_required",
        }
