# MedDetect Respiratorio — Plataforma del Doctor
## Especificación Funcional de los 10 Módulos Clínicos

> **Enfoque de Desarrollo:** 100% centrado en el flujo de trabajo del Médico Facultativo. 
> La plataforma integra asistencia continua por voz e inteligencia artificial explicable para reducir la carga cognitiva del profesional.

---

## 🏛️ Estructura General de los 10 Módulos Funcionales

```
MedDetect (Doctor Platform)
├── Panel Principal
├── Pacientes (Gestión & Ficha 360°)
├── Consultas Médicas (Historial, Escucha Asistida & Cierre)
├── Asistente de Voz (Global, Dictado y Lectura TTS)
├── Estudios e Imágenes (DICOM/PNG & Visor Clínico)
├── Inteligencia Artificial (Grad-CAM & Convalidación Médica)
├── Laboratorios y Documentos (Gasometrías, Hemograma & PCR)
├── Seguimiento Clínico (Split-View & Trazabilidad de Origen)
├── Informes y Alertas (Análisis Continuo & Tareas)
└── Perfil y Configuración (Credenciales & Preferencias de Voz)
```

---

## 📋 Detalle de Módulos

### 01. Panel Principal (Dashboard)
- Indicadores reales (Pacientes asignados, consultas en borrador, estudios finalizados, análisis IA esperando dictamen, alertas prioritarias).
- Acciones rápidas: Iniciar consulta, buscar paciente, revisar estudios completados, consultar novedades clínicas.
- Integración por voz directa: "¿Qué tengo pendiente hoy?", "Muéstrame los estudios que terminaron de analizarse", "Abre la última consulta que estaba revisando".

### 02. Gestión de Pacientes
- **Lista:** Código interno, nombre, edad, fecha última consulta, última actividad clínica, estado de seguimiento.
- **Registro:** Creación rigurosa de datos clínicos (factores de riesgo respiratorio sin inventar datos).
- **Perfil Integral 360°:** Visión unificada con pestañas de Antecedentes, Consultas, Síntomas/Evolución, Estudios RX, Laboratorios, Resultados IA, Evaluaciones y Auditoría.
- Acciones directas desde perfil: Iniciar consulta, cargar estudio, solicitar resumen por voz.

### 03. Consultas Médicas
- **Pantalla A. Lista:** Filtros por paciente, fecha y estados claros: *Borrador*, *En curso*, *Pendiente de revisión*, *Finalizada*.
- **Pantalla B. Consulta Activa:** Identificación, Motivo de consulta, Síntomas estructurados, Antecedentes, Observaciones clínicas, Estudios vinculados, Evaluación médica, Plan de tratamiento y Asistente de escucha asistida.
- **Pantalla C. Revisión y Cierre:** Convalidación facultativa obligatoria antes del archivo legal de la atención.

### 04. Asistente de Voz del Doctor (Global y Ubicuo)
- Botón accesible de forma permanente en todas las pantallas.
- Funcionalidades:
  1. **Navegación por voz:** Abrir módulos, buscar pacientes, abrir consultas.
  2. **Escucha asistida:** Transcripción Whisper y estructuración de entidades clínicas.
  3. **Dictado por voz:** Campos específicos de texto editable.
  4. **Preguntas clínicas:** Consultas sobre antecedentes o evolución del paciente activo.
  5. **Respuesta hablada (TTS + Texto):** El doctor puede escuchar resúmenes mientras examina al paciente.
  6. **Confirmación de acciones:** Prevenir ejecuciones accidentales en acciones sensibles.
  7. **Alternativa manual total:** Operabilidad completa con teclado/ratón en caso de fallo de micrófono.

### 05. Estudios e Imágenes Médicas
- Carga de imágenes torácicas (AP/PA/Lateral), asociación con paciente/consulta, visor con zoom, brillo y contraste, estado de procesamiento y hash SHA-256 de integridad.

### 06. Inteligencia Artificial (Visión y Explicabilidad)
- Inferencia de patología (Neumonía bacteriana, viral, COVID-19, Normal, Opacidades).
- Explicabilidad Grad-CAM interactiva con opacidad regulable del mapa térmico.
- Registro de versión de modelo, fecha de inferencia y **convalidación médica obligatoria** (Aprobar o Discrepar con justificación clínica).

### 07. Laboratorios y Documentos Clínicos
- Registro e importación de pruebas complementarias (Gasometría arterial, PCR, Dímero D, Hemograma, Cultivo de esputo).
- Valores numéricos, unidades, rangos de referencia normales y alertas de valores críticos.
- Comparativa temporal entre muestras.

### 08. Seguimiento Clínico e Historial Integrado
- Cronología longitudinal con etiquetas de procedencia explícita: `[Profesional]`, `[Paciente]`, `[Documento]`, `[Modelo IA]`, `[Sistema]`.
- Comparador visual Split-View sincronizado (Estudio Basal Día 1 vs Estudio de Control Día 14).
- Observaciones evolutivas y marcado de reportes revisados.

### 09. Informes y Alertas Clínicas
- Motor de análisis continuo: Evaluación de saturación de O2 (<90%), score CURB-65 / NEWS2, taquipnea y opacidades extensas.
- Bandeja de tareas clínicas y hallazgos críticos pendientes de dictamen.
- Generador de resúmenes de interconsulta o alta clínica.

### 10. Perfil y Configuración del Doctor
- Identificación profesional, especialidad, número de registro médico institucional.
- Configuración del asistente de voz (velocidad de síntesis, acento, sensibilidad, comandos rápidos).
- Privacidad, seguridad y trazabilidad inmutable de accesos clínicos.

---

## 🔒 Reglas del Sistema Médico
1. El asistente de voz está presente en TODAS las vistas mediante barra/botón interactivo flotante y accesible.
2. Los datos autogenerados o inferidos por IA siempre se diferencian visualmente de los confirmados por el médico.
3. Se garantiza trazabilidad, fecha y procedencia en cada registro clínico.
4. El sistema ofrece siempre alternativa 100% manual por interfaz gráfica.
