# MedDetect Respiratorio — Plataforma del Personal de Laboratorio
## Especificación Funcional de los Módulos de Laboratorio Clínico

> **Enfoque de Rol:** 100% centrado en el flujo de trabajo del **Tecnólogo Médico y Bioquímico de Laboratorio**. 
> Sustituye al perfil previo de radiólogo con una plataforma integral para procesar solicitudes, registrar resultados cuantitativos/cualitativos, adjuntar informes analíticos, validar con lista de comprobación de calidad, gestionar incidencias y alimentar el expediente clínico del médico.

---

## 🏛️ Estructura de Navegación del Personal de Laboratorio

```
MedDetect (Laboratory Platform)
├── Panel de Control (Métricas operativas reales, pendientes e incidencias)
├── Solicitudes de Estudios (Bandeja médica y recepción manual autorizada)
├── Registro de Resultados (Formularios estructurados, parámetros y borradores)
├── Documentos e Informes (Carga segura de PDFs analíticos y asociación)
├── Revisión y Validación (Control de integridad, checklist y publicación)
├── Seguimiento de Estudios (Ciclo de vida: Recibido ➔ En proceso ➔ Validado)
├── Historial y Búsqueda (Trazabilidad, versiones corregidas y comparativa)
├── Notificaciones e Incidencias (Bloqueos de muestra, retrasos y aclaraciones)
├── Asistente de Voz (Comandos de navegación, dictado técnico y resúmenes)
└── Perfil y Configuración (Credenciales de laboratorio y seguridad)
```

---

## 📋 Detalle de Pantallas y Funcionalidades

### 1. Panel de Control (Dashboard)
- **Indicadores en tiempo real:**
  - Solicitudes pendientes de procesar.
  - Estudios en proceso técnico.
  - Resultados pendientes de validación facultativa.
  - Incidencias operativas abiertas (muestras hemolizadas, datos faltantes).
- **Acciones Rápidas:**
  - Recepción manual autorizada inmediata.
  - Registro directo de resultados.
  - Carga de informe PDF.
  - Bandeja de validación urgente.
- **Búsqueda global** por código de estudio o paciente.

### 2. Solicitudes de Estudios
- **Bandeja unificada:**
  - Solicitudes emitidas por médicos desde la consulta MedDetect.
  - Recepción manual de solicitudes externas autorizadas con registro de procedencia.
- **Columnas clave:** Código de solicitud, Paciente (RUT e ID interno), Estudio requerido, Médico solicitante, Fecha/Hora, Prioridad (Normal / Urgente) y Estado.
- **Acciones:** Aceptar solicitud, Marcar en proceso, Registrar incidencia, Abrir formulario de resultados.

### 3. Registro de Resultados
- **Parámetros configurables según la prueba:**
  - Gasometría arterial: pH, PaO2, PaCO2, HCO3, SatO2, Lactato.
  - Marcadores inflamatorios: PCR ultrasensible, Procalcitonina, Ferritina, Dímero D.
  - Hemograma y coagulación: Leucocitos, Neutrófilos, Linfocitos, Plaquetas.
  - Microbiología respiratoria: Cultivo de esputo, Baciloscopía, Antígeno viral.
- **Estructura de cada parámetro:** Parámetro, Resultado numérico o cualitativo, Unidad de medida, Rango de referencia y Observaciones técnicas.
- **Control de borradores:** Permite guardar avances incompletos sin publicarlos al expediente.

### 4. Documentos e Informes
- Subida de informes analíticos en PDF firmados por el laboratorio.
- Vinculación estricta con paciente y código de solicitud.
- Visor de documentos integrado en pantalla.
- Marcado de estado documental: Pendiente de revisión, Aceptado, Rechazado (con motivo documentado).

### 5. Revisión y Validación
- **Lista de Comprobación de Calidad (Checklist Obligatorio):**
  - [x] Paciente y estudio correctamente asociados.
  - [x] Parámetros obligatorios completos.
  - [x] Valores y unidades verificados contra estándar del equipo.
  - [x] Rangos de referencia corresponden al laboratorio emisor.
  - [x] Informe adjunto coincide con la muestra.
  - [x] Observaciones técnicas registradas.
- **Decisión:**
  - **Validar:** Publica de forma vinculante al expediente médico con fecha, hora y responsable.
  - **Devolver para corrección:** Señala discrepancias al técnico sin publicar.
  - **No procesable:** Registra causa técnica (muestra insuficiente, coagulada).

### 6. Seguimiento de Estudios
- Visualización de etapas del ciclo de vida:
  `Recibido ➔ Aceptado ➔ En proceso ➔ Pendiente de validación ➔ Validado ➔ Entregado`
- Trazabilidad de estados excepcionales: Observado, Rechazado, Cancelado, Error de procesamiento.
- Monitor de tiempos y avisos de retraso respecto a plazos institucionales.

### 7. Historial y Búsqueda
- Búsqueda avanzada por filtros combinados.
- Trazabilidad inmutable de correcciones: si se rectifica un valor post-publicación, se genera una versión numerada conservando el historial y notificando al médico.
- Comparativa técnica de parámetros seriales del mismo paciente.

### 8. Notificaciones e Incidencias
- Centralización de incidencias operativas: código único, estudio afectado, descripción del problema, responsable y estado (Abierta, En revisión, Resuelta).

### 9. Asistente de Voz de Laboratorio
- **Comandos permitidos:**
  - *"Muéstrame las solicitudes pendientes"*.
  - *"Busca el estudio con código LAB-2026-041"*.
  - *"¿Qué resultados faltan por validar?"*.
  - *"Dictar observación técnica en el borrador"*.
  - *"Guarda este registro como borrador"*.
- **Restricción de seguridad:** La voz no autoriza ni publica resultados validados directamente sin confirmación humana explícita.

### 10. Perfil y Configuración
- Credenciales profesionales del tecnólogo/bioquímico.
- Institución / Servicio de laboratorio asignado.
- Configuración de alertas de plazo y cierre de sesión seguro.

---

## 🔒 Reglas de Integración Clínica
1. **No a la auto-interpretación:** Un resultado validado por laboratorio no constituye un diagnóstico médico.
2. **Desacoplamiento seguro con IA:** Los resultados numéricos alimentan el expediente clínico pero no se inyectan sin validación técnica a modelos de visión o imágenes.
3. **Trazabilidad Inmutable:** Toda acción (recepción, edición, validación, rectificación) registra usuario responsable y marca de tiempo.
