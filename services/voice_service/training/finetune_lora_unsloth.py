"""
Script de Fine-Tuning Supervisado (SFT) con QLoRA (Low-Rank Adaptation)
Proyecto de Grado — MedDetect Resp-IA Platform
Entrena adaptadores LoRA (r=16, alpha=32) sobre Llama-3.2-3B-Instruct / Qwen2.5-3B
utilizando el corpus clínico propio: meddetect_resp_corpus.jsonl
"""

import json
import os
from typing import Dict, Any, List

CORPUS_PATH = os.path.join(os.path.dirname(__file__), "meddetect_resp_corpus.jsonl")

LORA_CONFIG = {
    "base_model": "unsloth/Llama-3.2-3B-Instruct-bnb-4bit",
    "lora_r": 16,
    "lora_alpha": 32,
    "lora_dropout": 0.05,
    "target_modules": [
        "q_proj",
        "k_proj",
        "v_proj",
        "o_proj",
        "gate_proj",
        "up_proj",
        "down_proj",
    ],
    "learning_rate": 2e-4,
    "lr_scheduler_type": "cosine",
    "per_device_train_batch_size": 4,
    "gradient_accumulation_steps": 4,
    "num_train_epochs": 5,
    "max_seq_length": 2048,
    "optim": "adamw_8bit",
}


def format_alpaca_medical_prompt(sample: Dict[str, Any]) -> str:
    """Formatea cada caso clínico del corpus MedDetect al formato de instrucción SFT."""
    instruction = (
        "Analiza el siguiente relato o dictado clínico respiratorio en español. "
        "Clasifica la patología según CIE-10, determina el nivel de triaje, "
        "el grado de disnea mMRC y genera la síntesis clínica estructurada."
    )
    output_json = json.dumps(
        {
            "predicted_class": sample["label"],
            "cie10": sample["cie10"],
            "diagnosis_name": sample["diagnosis_name"],
            "triage_level": sample["triage_level"],
            "mmrc_grade": sample["mmrc_grade"],
            "clinical_summary": sample["clinical_summary"],
        },
        ensure_ascii=False,
    )
    return (
        f"### Instrucción:\n{instruction}\n\n"
        f"### Entrada Clínica:\n{sample['text']}\n\n"
        f"### Respuesta Estructurada:\n{output_json}"
    )


def load_formatted_dataset() -> List[str]:
    if not os.path.exists(CORPUS_PATH):
        raise FileNotFoundError(f"No se encontró el corpus en {CORPUS_PATH}. Ejecute train_clinical_model.py primero.")
    prompts: List[str] = []
    with open(CORPUS_PATH, "r", encoding="utf-8") as f:
        for line in f:
            if line.strip():
                row = json.loads(line)
                prompts.append(format_alpaca_medical_prompt(row))
    return prompts


if __name__ == "__main__":
    samples = load_formatted_dataset()
    print(f"[MedDetect QLoRA SFT] Corpus cargado exitosamente: {len(samples)} casos clínicos formateados.")
    print(f"[MedDetect QLoRA SFT] Configuración LoRA: r={LORA_CONFIG['lora_r']}, alpha={LORA_CONFIG['lora_alpha']}, lr={LORA_CONFIG['learning_rate']}")
    print("Ejemplo de prompt de entrenamiento:\n" + "-" * 60)
    print(samples[0])

