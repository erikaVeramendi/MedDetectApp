import os
import sys

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
os.chdir(BASE_DIR)
if BASE_DIR not in sys.path:
    sys.path.insert(0, BASE_DIR)

from src.services.whisper_service import WhisperService
from src.services.ollama_service import OllamaService


def main() -> int:
    whisper = WhisperService()
    ollama = OllamaService()

    sample_dictation = (
        "Paciente de 64 años consulta por tos productiva con esputo verdoso de 5 días de evolución, "
        "disnea de medianos esfuerzos, sat o dos 88 por ciento, temperatura 38.4 grados, FC 104 latidos por minuto "
        "y FR 26 respiraciones por minuto. Crepitaciones húmedas en base pulmonar derecha. Antecedente de tabaquismo y epoc."
    )

    normalized = whisper.normalize_medical_text(sample_dictation)
    print(f"Texto Normalizado ASR: {normalized}")

    extracted = ollama.extract_entities(normalized)
    print(f"Motor NLP activo: {extracted['engine']}")
    print(f"Signos Vitales Extraídos: {extracted['vital_signs']}")
    print(f"Entidades Clínicas ({len(extracted['structured_entities'])}): {[e['key'] + '=' + e['value'] for e in extracted['structured_entities']]}")
    print(f"Impresión Diagnóstica: {extracted['clinical_impression']}")

    pulmi_resp = ollama.answer_pulmi_patient("Explícame mi última radiografía de tórax", "Carlos")
    print(f"Respuesta de Pulmi: {pulmi_resp['reply'][:90]}...")
    return 0


if __name__ == "__main__":
    sys.exit(main())

