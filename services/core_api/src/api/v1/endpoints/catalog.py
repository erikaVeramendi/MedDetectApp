from typing import Any, Dict, List, Optional
from fastapi import APIRouter, Query

router = APIRouter()

HEALTH_CENTERS: List[Dict[str, Any]] = [
    {
        "id": "hc_001",
        "name": "Hospital Clínico Central — Policlínico de Neumología y Tórax",
        "type": "Hospital de Alta Complejidad",
        "address": "Av. Libertador 1420, Pabellón B, Piso 3",
        "city": "Centro",
        "phone": "+56 2 2480 9100",
        "emergency_phone": "131",
        "hours": "Urgencias Respiratorias 24/7 • Consultas 08:00 - 19:00",
        "has_emergency": True,
        "has_xray": True,
        "has_spirometry": True,
        "specialties": ["Neumología", "Urgencia Respiratoria", "Radiología Torácica", "Laboratorio de Gases Arteriales"],
    },
    {
        "id": "hc_002",
        "name": "Centro Respiratorio Integral Norte (CESFAM / Policlínico ERA)",
        "type": "Centro de Atención Primaria Respiratoria (Sala ERA/IRA)",
        "address": "Av. Los Pinos 745, Sector Norte",
        "city": "Zona Norte",
        "phone": "+56 2 2511 3300",
        "emergency_phone": "131",
        "hours": "Lunes a Sábado 08:00 - 20:00",
        "has_emergency": False,
        "has_xray": True,
        "has_spirometry": True,
        "specialties": ["Control de Asma y EPOC", "Kinesioterapia Respiratoria", "Vacunatorio Influenza/Neumococo"],
    },
    {
        "id": "hc_003",
        "name": "Instituto Nacional del Tórax y Rehabilitación Pulmonar",
        "type": "Instituto Especializado",
        "address": "Calle José Manuel Infante 717",
        "city": "Providencia / Zona Oriente",
        "phone": "+56 2 2575 4000",
        "emergency_phone": "131",
        "hours": "Urgencias 24/7 • Policlínico 08:00 - 17:30",
        "has_emergency": True,
        "has_xray": True,
        "has_spirometry": True,
        "specialties": ["Neumología Intervencionista", "TAC de Alta Resolución", "Función Pulmonar", "Programa Tuberculosis"],
    },
    {
        "id": "hc_004",
        "name": "SAPU / Urgencia Respiratoria Sur",
        "type": "Servicio de Atención Primaria de Urgencia",
        "address": "Av. Gran Avenida 4890",
        "city": "Zona Sur",
        "phone": "+56 2 2619 8200",
        "emergency_phone": "131",
        "hours": "Atención Continua 24 horas",
        "has_emergency": True,
        "has_xray": True,
        "has_spirometry": False,
        "specialties": ["Crisis Asmática Aguda", "Nebulización y Oxigenoterapia", "Radiografía Portátil"],
    },
]

RESPIRATORY_EDUCATION: List[Dict[str, Any]] = [
    {
        "id": "edu_asma",
        "topic": "asma",
        "title": "Asma Bronquial: Control Diario y Prevención de Crisis",
        "summary": "El asma es una inflamación crónica reversible de los bronquios. Con el uso constante del inhalador controlador, puedes llevar una vida activa y sin despertares nocturnos.",
        "key_points": [
            "Usa tu inhalador de mantenimiento todos los días en los horarios indicados, aunque te sientas bien.",
            "Enjuaga tu boca con agua después de usar inhaladores con corticoides (como Budesonida).",
            "Identifica y evita desencadenantes: humo de tabaco, polvo, aire muy frío y cambios bruscos de temperatura.",
            "Lleva siempre contigo tu inhalador de rescate para esfuerzo o síntomas agudos.",
        ],
        "warning_signs": [
            "Falta de aire al hablar o caminar pocos pasos.",
            "Silbidos intensos en el pecho que no mejoran tras el inhalador de rescate.",
            "Coloración azulada o morada en labios o uñas.",
        ],
    },
    {
        "id": "edu_epoc",
        "topic": "epoc",
        "title": "EPOC: Cuidados Respiratorios y Rehabilitación Pulmonar",
        "summary": "La Enfermedad Pulmonar Obstructiva Crónica dificulta el paso del aire por los bronquios. Suspender el tabaco y el humo de leña, junto con tratamiento inhalado y caminatas suaves, protege tu capacidad pulmonar.",
        "key_points": [
            "Evita por completo el humo de cigarrillo, braseros y combustión de biomasa.",
            "Mantén al día tus vacunas anuales contra Influenza, Neumococo y COVID-19.",
            "Practica respiración con labios fruncidos cuando subas escaleras o sientas falta de aire.",
            "Reporta de inmediato si la flema aumenta de volumen o cambia a color amarillo/verdoso.",
        ],
        "warning_signs": [
            "Aumento marcado del ahogo en reposo (mMRC 4).",
            "Fiebre persistente mayor a 38 °C o somnolencia inusual.",
            "Hinchazón nueva en tobillos o dolor en el pecho.",
        ],
    },
    {
        "id": "edu_neumonia",
        "topic": "neumonia",
        "title": "Neumonía e Infecciones Respiratorias Bajas",
        "summary": "La neumonía es una infección de los sacos de aire (alvéolos) del pulmón que requiere evaluación médica oportuna, radiografía de tórax y completar estrictamente el tratamiento indicado.",
        "key_points": [
            "Si tu médico indicó antibióticos, completa todos los días y dosis sin suspenderlos antes.",
            "Mantén hidratación abundante con agua tibia y reposo según indicación clínica.",
            "Registra tu temperatura y evolución de la tos en el módulo 'Mi evolución' de MedDetect.",
        ],
        "warning_signs": [
            "Respiración muy rápida o hundimiento de las costillas al respirar.",
            "Puntada intensa en el costado al tomar aire o tos con hilos de sangre.",
            "Saturación de oxígeno menor a 92% en oxímetro de pulso.",
        ],
    },
    {
        "id": "edu_inhalador",
        "topic": "inhaladores",
        "title": "Técnica Correcta de Uso del Inhalador y Aerocámara",
        "summary": "Hasta el 60% del medicamento puede perderse si la técnica inhalatoria no es adecuada. Seguir los pasos correctos asegura que el fármaco llegue directamente a tus bronquios.",
        "key_points": [
            "1. Agita el inhalador durante 5 segundos en posición vertical y conéctalo a la aerocámara.",
            "2. Bota todo el aire suavemente fuera de la cámara antes de disparar.",
            "3. Presiona 1 puff y respira lento y profundo (o realiza 5 a 6 respiraciones tranquilas dentro de la aerocámara).",
            "4. Aguanta la respiración de 8 a 10 segundos y luego exhala suavemente.",
        ],
        "warning_signs": [
            "Si necesitas usar el inhalador de rescate más de 3 veces por semana, avisa a tu médico tratante.",
        ],
    },
    {
        "id": "edu_alarma",
        "topic": "urgencias",
        "title": "¿Cuándo Acudir de Inmediato a Urgencias Respiratorias?",
        "summary": "Reconocer a tiempo los signos de alarma respiratoria protege tu vida. Ante cualquiera de estos síntomas, acude presencialmente a Urgencias o llama al 131.",
        "key_points": [
            "Dificultad severa para respirar o incapacidad de decir frases completas sin ahogarte.",
            "Dolor opresivo o punzante intenso en el pecho.",
            "Expectoración con sangre (hemoptisis).",
            "Labios morados, confusión, mareo intenso o fiebre alta que no cede.",
        ],
        "warning_signs": [
            "No esperes una respuesta en línea ante estos síntomas: acude al centro de urgencias más cercano.",
        ],
    },
]


@router.get("/health-centers")
def list_health_centers(
    query: Optional[str] = Query(None),
    emergency_only: bool = Query(False),
) -> List[Dict[str, Any]]:
    results = HEALTH_CENTERS
    if emergency_only:
        results = [c for c in results if c.get("has_emergency")]
    if query and query.strip():
        q = query.strip().lower()
        results = [
            c
            for c in results
            if q in c["name"].lower()
            or q in c["city"].lower()
            or q in c["type"].lower()
            or any(q in sp.lower() for sp in c["specialties"])
        ]
    return results


@router.get("/respiratory-education")
def list_respiratory_education(
    query: Optional[str] = Query(None),
) -> List[Dict[str, Any]]:
    if not query or not query.strip():
        return RESPIRATORY_EDUCATION
    q = query.strip().lower()
    matched = [
        item
        for item in RESPIRATORY_EDUCATION
        if q in item["topic"].lower()
        or q in item["title"].lower()
        or q in item["summary"].lower()
        or any(q in kp.lower() for kp in item["key_points"])
    ]
    return matched if matched else RESPIRATORY_EDUCATION
