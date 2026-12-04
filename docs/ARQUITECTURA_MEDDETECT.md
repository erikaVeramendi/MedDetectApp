# MedDetect — Especificación Arquitectónica y Funcional del Sistema

> **Naturaleza del Proyecto:** Prototipo de investigación y apoyo a la toma de decisiones clínicas en patologías respiratorias. **No** es un dispositivo médico autónomo ni reemplaza el criterio del profesional de salud.

---

## 1. Visión General y Ecosistema

MedDetect unifica la captura clínica, el procesamiento de imágenes médicas con IA interpretable, la transcripción y estructuración de voz, y el seguimiento longitudinal del paciente en una plataforma cohesiva.

```
                    ┌─────────────────────────────────────────┐
                    │               MEDDETECT                 │
                    │      Plataforma Clínica Web (100%)       │
                    └────────────────────┬────────────────────┘
                                         │
                                         ▼
                                    FLUTTER WEB
                        (Profesional de Salud & Administrador)
                                         │
                                         │ REST API
                                         ▼
                                  FASTAPI BACKEND
                                         │
        ┌──────────────┬─────────────────┼─────────────────┬──────────────┐
        ▼              ▼                 ▼                 ▼              ▼
   PostgreSQL       Storage         Servicio IA         Whisper         Ollama
(Datos Clínicos) (Radiografías) (Modelos Resp./CAM) (Voz a Texto)   (LLM Local)
```

---

## 2. Matriz de Roles y Control de Acceso (RBAC)

| Módulo / Funcionalidad | Profesional de Salud | Administrador Institucional |
| :--- | :---: | :---: |
| **Acceso a Dashboard** | Vista clínica operativa | Vista institucional / KPIs |
| **Gestión de Pacientes** | Total (Crear, Editar, Ver) | Solo supervisión institucional |
| **Registro de Consulta** | Total | ❌ Sin acceso |
| **Carga de Imágenes Médicas** | Total | ❌ Sin acceso |
| **Ejecución de Análisis IA** | Total | ❌ Sin acceso |
| **Validación de Resultados IA**| Obligatoria por el médico | ❌ Sin acceso |
| **Seguimiento y Evolución** | Gestión y comparación split-view | Supervisión agregada |
| **Voz a Datos (Whisper+LLM)** | Registro clínico asistido | ❌ Sin acceso |
| **Métricas Institucionales** | Solo de sus pacientes | Total (datos agregados/anon.) |
| **Gestión de Usuarios y Roles**| ❌ Sin acceso | Total |
| **Auditoría de Accesos** | ❌ Sin acceso | Total |

---

## 3. Flujo Clínico End-to-End

```
LOGIN (Profesional)
  │
  ▼
DASHBOARD CLÍNICO (Alertas, Pendientes, Pacientes del día)
  │
  ▼
SELECCIÓN / ALTA DE PACIENTE
  │
  ├──► HISTORIAL CLÍNICO / TIMELINE
  │
  └──► NUEVA CONSULTA
         │
         ├── Motivo de consulta
         ├── Síntomas (Respiratorios estructurados + Generales)
         ├── Antecedentes & Factores de riesgo
         │   └── (Opcional: Dictado por Voz -> Whisper -> Ollama -> Validación médica)
         │
         ├── Evaluación médica inicial
         │
         └── ¿Requiere estudio radiológico?
               │
               ├── NO ──► Plan terapéutico / Observaciones ──► SEGUIMIENTO
               │
               └── SÍ ──► CARGA DE IMAGEN (Radiografía torácica)
                            │
                            ├── Envío a FastAPI -> Almacenamiento desacoplado
                            │
                            ├── SERVICIO DE IA
                            │     ├── Preprocesamiento OpenCV
                            │     ├── Inferencia (Modelo Respiratorio A/B/C)
                            │     └── Generación de Explicabilidad (Grad-CAM / Heatmap)
                            │
                            ├── VISUALIZACIÓN DE RESULTADOS
                            │     ├── Probabilidad estimada (%)
                            │     ├── Categorías evaluadas
                            │     ├── Mapa de calor / Región de interés
                            │     └── Aviso explícito: "Apoyo experimental"
                            │
                            ├── REVISIÓN Y VALIDACIÓN DEL MÉDICO (Obligatoria)
                            │     └── Dictamen profesional y notas clínicas
                            │
                            └── PLAN DE SEGUIMIENTO (Comparativa evolutiva temporal)
```

---

## 4. Pilares Tecnológicos

### 4.1. Frontend
- **Framework:** Flutter Web + Dart.
- **Enfoque de Plataforma:** Sistema web responsivo optimizado para navegadores clínicos modernos (Google Chrome, Microsoft Edge, Firefox, Safari).
- **Módulos:** Portal de Trabajo del Profesional Clínico y Panel de Gestión Institucional / Auditoría.

### 4.2. Backend & Orquestación
- **Framework:** Python + FastAPI.
- **Protocolo:** REST API con JWT para autenticación y autorización por roles (RBAC).
- **Auditoría:** Registro inmutable de eventos (`usuario`, `acción`, `recurso`, `timestamp`, `resultado`).

### 4.3. Persistencia de Datos
- **Base de Datos:** PostgreSQL (usuarios, pacientes, consultas, síntomas, antecedentes, seguimientos, logs de auditoría).
- **Almacenamiento de Archivos:** Desacoplado (Local filesystem / S3 compatible); PostgreSQL solo almacena metadatos y rutas relativas con hashes de integridad.

### 4.4. Ecosistema de Inteligencia Artificial
1. **Modelos de Visión (Imágenes Médicas):**
   - Inferencia modular en PyTorch/TensorFlow preentrenados y adaptados (Transfer Learning).
   - Métricas de validación: Accuracy, Sensibilidad/Recall, Especificidad, Precisión, F1-Score, AUC-ROC y Matriz de Confusión.
   - **Explicabilidad:** Grad-CAM / mapas de atención para justificar la región pulmonar de interés.
2. **Transcripción por Voz:**
   - OpenAI Whisper (local/autohospedado).
3. **Estructuración y Asistente (LLM):**
   - Ollama con modelos locales (p.ej., LLaMA / Mistral cuantizados).
   - Conversión de lenguaje natural a entidades clínicas estructuradas (síntomas, duración, antecedentes).
   - El médico siempre valida antes de guardar en la ficha clínica.

---

## 5. Delimitaciones y Fronteras Claras (Lo que NO es)

- ❌ **No es un ERP / HIS hospitalario:** Sin facturación, inventario, farmacia de almacén, camas ni quirófanos.
- ❌ **No es un diagnóstico automático:** La IA nunca emite un diagnóstico definitivo; provee soporte probabilístico con mapa de calor.
- ❌ **No es un PACS completo:** Almacena y procesa los estudios pertinentes a la investigación respiratoria de MedDetect.
- ❌ **No es un chatbot médico autónomo:** El asistente del paciente no prescribe ni altera tratamientos; orienta y deriva.
- ❌ **No es un modelo monolítico:** La arquitectura de IA permite múltiples modelos intercambiables según el tipo de patología evaluada.

---

## 6. Módulos Funcionales de la Web

1. **Autenticación & Seguridad:** Login, RBAC automático, gestión de sesiones, recuperación.
2. **Dashboard Clínico:** Foco en acciones pendientes (alertas, consultas de hoy, revisiones de IA).
3. **Gestión de Pacientes:** Registro, búsqueda rápida, datos demográficos y clínicos relevantes.
4. **Ficha Integral del Paciente:** Vista 360° (Consultas, Imágenes, IA, Seguimiento, Documentos).
5. **Consulta / Atención:** Flujo por pasos (Motivo, Síntomas, Antecedentes, Evaluación, Estudios, IA).
6. **Imágenes Médicas:** Carga, previsualización, metadatos y asociación a consulta.
7. **Motor de IA & Explicabilidad:** Pipeline de inferencia desacoplado con mapa de atención.
8. **Revisión y Resultados:** Panel interactivo donde el profesional convalida o refuta el apoyo de la IA.
9. **Historial & Timeline:** Evolución cronológica de cada intervención.
10. **Seguimiento & Comparación:** Visor comparativo (imagen inicial vs. imagen de control y evolución de síntomas).
11. **Módulo de Voz:** Interfaz de grabación, Whisper para transcripción y Ollama para estructuración.
12. **Asistente Clínico Interno:** Búsqueda y síntesis de la ficha del paciente sin alucinaciones.
13. **Alertas Clínicas e Institucionales:** Notificaciones de seguimientos vencidos y resultados pendientes.
14. **Dashboard y Estadísticas Institucionales:** Reportes basados exclusivamente en datos agregados y anonimizados.
15. **Administración de Usuarios y Permisos:** Alta, baja y asignación de roles.
16. **Perfil y Configuración:** Parámetros de usuario e institución.
17. **Auditoría:** Registro de trazabilidad y cumplimiento de privacidad.
