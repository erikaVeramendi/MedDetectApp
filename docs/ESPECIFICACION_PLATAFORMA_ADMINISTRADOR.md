# MedDetect Respiratorio — Especificación de la Plataforma del Administrador Institucional

## 1. Objetivo y Alcance del Módulo
El Administrador Institucional es el responsable de la gobernanza técnica, seguridad, gestión de usuarios y supervisión operativa de la plataforma MedDetect. Sus responsabilidades comprenden:

- **Gestión de cuentas:** Altas, modificaciones, suspensiones y bajas controladas de médicos y personal de laboratorio.
- **Roles y permisos:** Asignación explícita según el principio de mínimo privilegio en los tres roles del sistema (Médico, Personal de Laboratorio y Administrador).
- **Instituciones y centros:** Configuración organizativa multi-centro y parámetros operativos por hospital/clínica.
- **Supervisión técnica:** Monitoreo del estado del backend FastAPI, base de datos PostgreSQL, almacenamiento de archivos, microservicios de IA y reconocimiento de voz Whisper/Ollama.
- **Gestión de incidencias técnicas:** Detección, categorización, resolución y cierre de problemas operativos sin acceso al expediente clínico.
- **Gobernanza de Inteligencia Artificial:** Catálogo de modelos, versiones activas, métricas de inferencia, control de fallos y reprocesamiento seguro.
- **Auditoría inmutable y seguridad:** Bitácora protegida contra alteraciones, revocación de sesiones, políticas de contraseñas y alertas de accesos no autorizados.
- **Configuración general:** Parámetros de la plataforma, cuotas de almacenamiento, formatos autorizados y tiempos SLA.

> [!IMPORTANT]
> **Límites éticos y clínicos del Administrador:**
> El administrador **no** es responsable de emitir diagnósticos clínicos, modificar notas de evolución o anamnesis en nombre del médico, ni validar resultados analíticos de laboratorio por el mero hecho de ostentar privilegios técnicos. Los datos y documentos clínicos están protegidos por segregación criptográfica.

---

## 2. Estructura de Navegación (11 Módulos Funcionales)
La interfaz del Administrador se organiza de manera clara, profesional y **sin prefijos numéricos**:

1. **Panel de Control:** Resumen de usuarios activos, servicios técnicos, procesamiento IA e incidencias abiertas.
2. **Gestión de Usuarios:** Catálogo institucional de cuentas, altas, edición y suspensión con trazabilidad.
3. **Roles y Permisos:** Matriz explícita de privilegios para Médico, Personal de Laboratorio y Administrador.
4. **Instituciones y Centros:** Configuración de sedes hospitalarias, departamentos y asociaciones de personal.
5. **Datos y Almacenamiento:** Monitoreo de volúmenes de almacenamiento privado, cuotas y respaldos automáticos.
6. **Modelos de IA y Procesamiento:** Catálogo de modelos, versiones desplegadas, tasa de éxito y colas de tareas.
7. **Supervisión Técnica:** Estado de salud en tiempo real de API, DB, Storage, Whisper y Ollama.
8. **Incidencias Técnicas:** Mesa de ayuda y resolución de problemas de infraestructura y conectividad.
9. **Auditoría y Seguridad:** Bitácora inmutable de eventos sensibles, sesiones activas y control de accesos.
10. **Configuración General:** Parámetros globales del sistema, límites de subida y formatos permitidos.
11. **Perfil y Acceso:** Credenciales administrativas, autenticación de doble factor y preferencias.

---

## 3. Matriz de Permisos por Rol

| Funcionalidad | Administrador | Médico Especialista | Personal de Laboratorio |
| :--- | :---: | :---: | :---: |
| **Gestionar Cuentas y Roles** | **Sí** | No | No |
| **Configurar Sistema e Instituciones** | **Sí** | No | No |
| **Consultar Pacientes Autorizados** | Solo si está explícitamente autorizado | **Sí** (asignados) | Solo datos mínimos necesarios |
| **Crear y Gestionar Consultas Médicas** | **No** | **Sí** | No |
| **Solicitar Estudios Diagnósticos** | **No** | **Sí** | No (solo recepción externa) |
| **Registrar Resultados de Laboratorio** | **No** | No | **Sí** |
| **Validar Resultados de Laboratorio** | **No** | No | **Sí** (con autorización) |
| **Revisar Análisis Clínicos de IA** | **No** | **Sí** | No |
| **Supervisar Modelos Técnicos de IA** | **Sí** | Solo uso clínico | No |
| **Gestionar Incidencias Técnicas** | **Sí** (resolver) | Reportar | Reportar |
| **Consultar Auditoría Inmutable** | **Sí** | No | No |
| **Consultar Historial Clínico Completo** | Solo con autorización específica | **Sí** (asistencial) | Solo necesario para la prueba |

---

## 4. Flujos de Trabajo Administrativos

### Flujo A. Alta de nuevo Profesional (Médico o Laboratorio)
```mermaid
graph TD
    A[Admin ingresa a Gestión de Usuarios] --> B[Introduce Nombre, Email, Institución y Rol]
    B --> C[Sistema valida unicidad y requisitos de seguridad]
    C --> D[Genera invitación segura con token de un solo uso]
    D --> E[Usuario activa su cuenta y define credenciales]
    E --> F[Registro inmutable en Audit Log]
```

### Flujo B. Resolución de Incidencia Técnica
```mermaid
graph TD
    A[Error detectado por monitor o reportado por usuario] --> B[Creación de Incidencia: INC-ADM-XXX]
    B --> C[Admin examina logs técnicos y componentes afectados]
    C --> D[Aplicación de acción correctiva en backend/servicio]
    D --> E[Verificación de salud del componente]
    E --> F[Registro de notas de resolución y Cierre]
```

### Flujo C. Actualización de Modelo de IA
```mermaid
graph TD
    A[Recepción de nueva versión de pesos/modelo IA] --> B[Registro de versión, autor y fecha de despliegue]
    B --> C[Verificación de compatibilidad y pruebas técnicas]
    C --> D[Pase a Producción sin sobrescribir análisis pasados]
    D --> E[Resultados históricos conservan versión de origen]
```

### Flujo D. Suspensión Segura de Cuenta
```mermaid
graph TD
    A[Admin selecciona cuenta de usuario] --> B[Registro del motivo formal de suspensión]
    B --> C[Confirmación obligatoria con diálogo de advertencia]
    C --> D[Revocación inmediata de sesiones activas JWT]
    D --> E[Conservación estricta de registros históricos y documentos]
```

---

## 5. Requisitos Funcionales (RF-ADM)

- **RF-ADM-01:** Crear, editar, activar, suspender y deshabilitar cuentas con validación de email institucional.
- **RF-ADM-02:** Asignar y revocar roles (*Administrador*, *Médico*, *Laboratorio*) con verificación de compatibilidad.
- **RF-ADM-03:** Gestionar instituciones médicas, servicios y pertenencia de usuarios.
- **RF-ADM-04:** Panel de control con métricas reales: usuarios activos/suspendidos, servicios, colas y alertas.
- **RF-ADM-05:** Monitoreo de cuotas de almacenamiento, fallos de carga y políticas de respaldo.
- **RF-ADM-06:** Catálogo y gobernanza de modelos de IA con control de versiones y trazabilidad de inferencia.
- **RF-ADM-07:** Supervisión técnica en tiempo real del estado de API FastAPI, DB PostgreSQL, Storage, Whisper y Ollama.
- **RF-ADM-08:** Gestión integral del ciclo de vida de incidencias técnicas (Abierta ➔ En investigación ➔ Resuelta ➔ Cerrada).
- **RF-ADM-09:** Consulta de bitácora de auditoría inmutable con filtros por fecha, usuario, recurso y tipo de evento.
- **RF-ADM-10:** Configuración global de la plataforma (SLA, límites de archivo, formatos admitidos, zona horaria).
- **RF-ADM-11:** Supervisión de servicios transversales de voz (Whisper ASR, Coqui/WebSpeech TTS).
- **RF-ADM-12:** Asistente de voz administrativo para navegación, consultas operativas y dictado de notas técnicas.
- **RF-ADM-13:** Auditoría obligatoria de toda operación privilegiada (cambios de rol, suspensiones, configuraciones).
- **RF-ADM-14:** Protección de datos: el administrador no tiene acceso indiscriminado a historias clínicas ni imágenes de pacientes.

---

## 6. Modelo de Datos Lógico (Entidades Administrativas)

- `users`: Identificador único, nombre completo, email, rol, estado (`activo`, `suspendido`, `pendiente`), fecha de creación y último acceso.
- `institutions`: Identificador, nombre de la institución, código clínico, dirección, estado y parámetros.
- `user_institutions`: Relación N:M entre usuarios e instituciones autorizadas.
- `roles_permissions`: Matriz de permisos funcionales por rol.
- `service_health`: Estado técnico de cada componente (`Operativo`, `Degradado`, `No disponible`), latencia y última comprobación.
- `ai_model_registry`: Nombre, versión (`v2.4-resnet`, etc.), tarea (`Detección Neumonía`, etc.), estado, precisión y fecha de despliegue.
- `incidents`: Código único (`INC-2026-XXX`), título, descripción técnica, componente, severidad, estado, responsable y resolución.
- `audit_logs`: Hash del evento, timestamp, usuario responsable, IP/terminal, acción, entidad afectada y resultado.
- `system_settings`: Claves y valores globales de configuración institucional.
