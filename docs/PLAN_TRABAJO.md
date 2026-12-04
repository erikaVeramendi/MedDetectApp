# Plan de Trabajo Maestro — MedDetect

> [!IMPORTANT]
> **Propósito del Plan:** Este documento sirve como guía operativa permanente para el desarrollo de MedDetect. Define las fases secuenciales, entregables técnicos, criterios de aceptación y la división clara entre investigación académica y desarrollo de software.

```mermaid
gantt
    title Cronograma General de Desarrollo MedDetect (Solo Web)
    dateFormat  YYYY-MM-DD
    section Fase 0 & 1: Base
    Configuración de Entorno y Git Base     :f0, 2026-10-16, 2d
    Modelado ER PostgreSQL y FastAPI Base   :f1, after f0, 5d
    RBAC y Módulo de Auditoría              :f2, after f1, 3d
    section Fase 2: Web Médica
    Flutter Web Core y Dashboard Clínico    :f3, after f2, 6d
    Ficha del Paciente y Consulta Médica    :f4, after f3, 6d
    section Fase 3: IA & Imágenes
    Pipeline de Imágenes y Storage          :f5, after f4, 4d
    Inferencia Modular y Explicabilidad CAM :f6, after f5, 7d
    Panel de Revisión Médica                :f7, after f6, 4d
    section Fase 4: Seguimiento
    Historial Temporal y Comparador Visual  :f8, after f7, 5d
    Sistema de Alertas Clínicas             :f9, after f8, 3d
    section Fase 5: Voz & NLP
    Integración Whisper (Voz a Texto)       :f10, after f9, 4d
    Estructuración con Ollama (LLM)         :f11, after f10, 5d
    section Fase 6: Cierre
    Dashboard Admin, Auditoría y Evaluación :f12, after f11, 6d
```

---

## Matriz de Fases y Entregables

### Fase 0: Preparación de Entorno y Arquitectura de Carpetas
*Objetivo: Garantizar un espacio de trabajo con permisos plenos de lectura/escritura y tooling listo.*

- [x] **0.1.** Configurar permisos de escritura en la carpeta de trabajo (`C:\Users\gabri\MedDetect`).
- [x] **0.2.** Organización local de carpetas desacopladas (Frontend Web, Microservicios y Scripts).
- [x] **0.3.** Definir estructura desacoplada:
  - `/clients/meddetect_web` (Flutter Web para profesional y administrador)
  - `/services/core_api` (FastAPI, SQLAlchemy/Alembic, Pydantic, PostgreSQL)
  - `/services/ai_service` (Inferencia de visión, Grad-CAM, preprocesamiento OpenCV)
  - `/services/voice_service` (Whisper voz a texto + Ollama estructuración NLP)
  - `/docs` (Especificaciones, arquitectura y manuales)

---

### Fase 1: Núcleo de Datos y Backend (FastAPI + PostgreSQL)
*Objetivo: Establecer la persistencia relacional, seguridad de acceso y trazabilidad auditada.*

- [ ] **1.1. Modelo Entidad-Relación (ER):**
  - Tablas: `usuarios`, `roles`, `permisos`, `instituciones`, `pacientes`, `consultas`, `sintomas`, `antecedentes`, `estudios_imagenes`, `analisis_ia`, `seguimientos`, `alertas`, `auditoria`.
- [ ] **1.2. Autenticación y Autorización (RBAC):**
  - Flujo JWT con expiración y roles asignados automáticamente (Profesional, Administrador, Paciente).
  - Middleware de auditoría inmutable para registrar: `quién`, `cuándo`, `recurso` y `acción realizada`.
- [ ] **1.3. Endpoints REST Core:**
  - CRUD de pacientes con filtros de búsqueda rápida.
  - Endpoints de consultas clínicas estructuradas.
  - Endpoints para metadatos de imágenes y almacenamiento desacoplado en disco.

---

### Fase 2: Frontend Web Clínico (Flutter Web — Nivel Profesional)
*Objetivo: Crear el entorno de trabajo del médico, priorizando agilidad operativa y claridad visual.*

- [ ] **2.1. Autenticación y Redirección Inteligente:**
  - Login limpio con redirección automática según rol sin selección manual.
- [ ] **2.2. Dashboard del Profesional:**
  - Tarjetas de acción inmediata: Consultas del día, Seguimientos pendientes, Análisis IA listos para validar.
  - Lista de pacientes recientes y alertas visuales.
- [ ] **2.3. Gestión de Pacientes:**
  - Buscador reactivo por nombre, documento o estado.
  - Formulario de alta rápido y focalizado (identificación + antecedentes de riesgo respiratorio).
- [ ] **2.4. Ficha Integral del Paciente (Visión 360°):**
  - Pestañas: Información General, Consultas, Imágenes, Análisis IA, Historial y Seguimiento.
- [ ] **2.5. Módulo de Consulta Médica Estructurada:**
  - Flujo por etapas: Motivo $\rightarrow$ Síntomas (categorías respiratorias y generales) $\rightarrow$ Antecedentes $\rightarrow$ Evaluación física $\rightarrow$ Solicitud de estudio.

---

### Fase 3: Módulo de Imágenes Médicas y Servicio de IA (Computer Vision)
*Objetivo: Integrar el análisis experimental de radiografías de tórax con explicabilidad visual estricta.*

- [ ] **3.1. Carga y Procesamiento de Imágenes:**
  - Componente drag-and-drop en Flutter Web para radiografías torácicas.
  - Validación de formato, tamaño y preprocesamiento con OpenCV en FastAPI.
  - Almacenamiento desacoplado con generación de hash de integridad.
- [ ] **3.2. Servicio de Inferencia Desacoplado:**
  - Adaptador para modelos intercambiables (Modelo A, B, C...).
  - Cálculo de probabilidad estimada (%) y clase detectada.
- [ ] **3.3. Motor de Explicabilidad (Grad-CAM):**
  - Generación de mapa de atención superpuesto sobre la radiografía para resaltar la región pulmonar de interés.
- [ ] **3.4. Interfaz de Revisión Médica:**
  - Visualización del estudio + resultado probabilístico + mapa de calor + advertencia legal/ética.
  - Campo obligatorio de dictamen profesional antes de confirmar el registro.

---

### Fase 4: Seguimiento Longitudinal y Comparación Temporal
*Objetivo: Acompañar la evolución del paciente en el tiempo, clave diferenciadora de MedDetect.*

- [ ] **4.1. Línea Temporal / Historial Clínico:**
  - Vista cronológica interactiva con todas las consultas, cambios de síntomas y estudios previos.
- [ ] **4.2. Visor Comparativo de Evolución:**
  - Pantalla dividida: Radiografía inicial (basal) vs. Radiografía de control (seguimiento).
  - Comparativa de estado de síntomas y respuesta al tratamiento.
- [ ] **4.3. Motor de Alertas de Seguimiento:**
  - Detección de pacientes con seguimiento pendiente o retrasado para el panel del médico.

---

### Fase 5: Módulo de Voz (Whisper) y Asistente Lingüístico (Ollama)
*Objetivo: Acelerar el registro clínico mediante dictado por voz y extracción automatizada de datos.*

- [ ] **5.1. Captura de Audio en Flutter Web:**
  - Grabación directa desde el navegador y envío al backend.
- [ ] **5.2. Transcripción con Whisper:**
  - Servicio local de transcripción precisa de terminología médica.
- [ ] **5.3. Estructuración con Ollama (LLM Local):**
  - Prompting estructurado para convertir texto libre en JSON (síntoma, duración, fiebre: sí/no, medicación actual).
- [ ] **5.4. Interfaz de Confirmación Médica:**
  - El médico visualiza los campos extraídos, edita cualquier discrepancia y aprueba con un solo clic.

---

### Fase 6: Panel Institucional, Auditoría y Validación Académica
*Objetivo: Cumplimiento de gestión de la institución y rigor científico para la defensa del proyecto.*

- [ ] **6.1. Dashboard Institucional:**
  - KPIs agregados: Volumen de atenciones, número de análisis de IA ejecutados, seguimientos completados.
  - Privacidad estricta: No expone diagnósticos individuales de pacientes al administrador.
- [ ] **6.2. Administración de Usuarios y Auditoría:**
  - Altas, bajas, reseteo de credenciales y log completo de eventos del sistema.
- [ ] **6.3. Métricas de Rendimiento Académico:**
  - Extracción de métricas de los modelos de visión: *Accuracy, Sensibilidad/Recall, Especificidad, Precisión, F1-Score, Matriz de Confusión y AUC-ROC*.
  - Medición de métricas de usabilidad de la plataforma web.

---

## Tabla de Dependencias y Estado Actual

| Fase | Módulo | Dependencia Previa | Estado |
| :--- | :--- | :--- | :---: |
| **Fase 0** | Configuración de Permisos y Repositorio | - | 🟡 En curso |
| **Fase 1** | Modelado ER PostgreSQL & Auth FastAPI | Fase 0 | ⚪ Pendiente |
| **Fase 2** | Flutter Web (Dashboard & Pacientes) | Fase 1 | 🟢 UI Mock Lista |
| **Fase 3** | Carga de Imágenes & IA Explicable | Fase 1, Fase 2 | 🟢 UI Mock Lista |
| **Fase 4** | Seguimiento y Comparativa Temporal | Fase 2, Fase 3 | 🟢 UI Mock Lista |
| **Fase 5** | Dictado por Voz (Whisper + Ollama) | Fase 2 | 🟢 UI Mock Lista |
| **Fase 6** | Panel Institucional & Evaluación Científica | Todas las anteriores | 🟢 UI Mock Lista |
