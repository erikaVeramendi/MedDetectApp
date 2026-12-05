# MedDetect — Plataforma Web de Asistencia Clínica en Patologías Respiratorias

> **Naturaleza del Sistema:** Prototipo de investigación y soporte clínico para el personal de salud (médicos, radiólogos y administradores). No reemplaza el criterio del profesional facultativo.

---

## 🏛️ Arquitectura del Repositorio (Enfoque 100% Web)

El proyecto está diseñado bajo una arquitectura desacoplada orientada a la web clínica:

```
MedDetect/
├── clients/
│   ├── meddetect_web/        # Plataforma Web original intacta (Flutter Web)
│   └── meddetect_mobile/     # Aplicación Móvil nativa Flutter (Control por voz transversal Paciente & Médico)
├── services/
│   ├── core_api/             # Backend FastAPI compartido (Auth JWT, RBAC, Pacientes, Consultas, Citas, Portal)
│   ├── ai_service/           # Microservicio de IA (Preprocesamiento OpenCV, Inferencia & Grad-CAM)
│   └── voice_service/        # Microservicio de Voz & NLP (Whisper + Clasificador CIE-10 + Ollama + Intenciones)
├── scripts/                  # Scripts de ejecución local (.ps1 para Web, Móvil y Microservicios)
├── docs/
│   ├── ARQUITECTURA_MEDDETECT.md # Especificación arquitectónica y matriz de roles
│   └── PLAN_TRABAJO.md           # Plan de trabajo y fases de desarrollo
└── README.md                 # Este documento
```

---

## 🚀 Módulos de la Plataforma Web (`clients/meddetect_web`)

1. **Dashboard Clínico:** Panel interactivo con KPIs de atención, alertas prioritarias y validaciones de IA pendientes.
2. **Gestión Integral de Pacientes:** Ficha clínica 360°, registro con factores de riesgo respiratorio y búsqueda reactiva.
3. **Consulta Médica Estructurada:** Triage asistido (motivo de consulta, semiología respiratoria, signos vitales y solicitud de estudios).
4. **Carga y Análisis de Radiografías:** Validación de formato, proyección radiológica (PA/AP), hash SHA-256 e inferencia modular.
5. **Explicabilidad Visual (Grad-CAM):** Mapa de calor térmico sobre radiografías torácicas, probabilidades de patología y **convalidación médica obligatoria**.
6. **Seguimiento Longitudinal (Split-View):** Comparador visual lado a lado entre estudio basal (Día 1) y estudio de control (Día 14).
7. **Dictado Clínico por Voz:** Transcripción mediante Whisper y estructuración de entidades con LLM (Ollama).
8. **Panel Institucional y Auditoría:** Supervisión agregada, KPIs anonimizados, gestión de usuarios y trazabilidad inmutable de accesos.

---

## 🛠️ Tecnologías Utilizadas

- **Frontend:** Flutter Web (Dart 3.x), Material 3, GoRouter, Provider.
- **Backend:** Python 3.11+, FastAPI, SQLAlchemy, Alembic, Pydantic, PostgreSQL / SQLite.
- **Computer Vision & IA:** PyTorch, OpenCV, Grad-CAM, EfficientNet.
- **Audio & NLP:** OpenAI Whisper (Local), Ollama (LLM cuantizado local).
