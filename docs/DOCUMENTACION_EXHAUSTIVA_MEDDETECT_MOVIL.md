# Documentación Exhaustiva — MedDetect Móvil (Flutter)

> **Propósito del documento:** Referencia técnica y funcional completa de la aplicación móvil nativa **MedDetect Móvil** (`clients/meddetect_mobile`), su integración en tiempo real con **MedDetect Web** (`clients/meddetect_web`), el backend compartido en **FastAPI**, la base de datos única **PostgreSQL (`meddetect_db`)**, los microservicios de **Visión IA (Grad-CAM)**, **Voz y NLP (Whisper + Clasificador CIE-10 + Ollama)**, el sistema de **control transversal por voz** y las **notificaciones reales en Android**.
>
> **Naturaleza clínica:** Prototipo de apoyo clínico y seguimiento en patologías respiratorias. La inteligencia artificial nunca emite un diagnóstico definitivo autónomo ni reemplaza el criterio del profesional médico; todo hallazgo radiológico o registro sensible exige validación humana explícita.

---

## 1. Visión General y Arquitectura del Ecosistema

**MedDetect Móvil** no es un sistema aislado ni un clon desconectado: es la interfaz móvil nativa en **Flutter (Android / iOS)** del mismo ecosistema **MedDetect** que la plataforma web original.

- **Plataforma Web original (`clients/meddetect_web`):** Permanece **100 % intacta** y operativa para trabajo clínico de escritorio, laboratorio y administración institucional.
- **Aplicación Móvil nativa (`clients/meddetect_mobile`):** Diseñada específicamente para uso ágil con una mano, notificaciones en tiempo real, recordatorios, consulta rápida y **control transversal por voz en español** tanto para el **Paciente** como para el **Médico**.
- **Fuente única de verdad:** Ambas interfaces consumen los **mismos microservicios**, la **misma base de datos PostgreSQL (`meddetect_db`)**, el **mismo almacenamiento de archivos (`/media/radiographs` y `/media/documents`)** y los **mismos usuarios, contraseñas (bcrypt), tokens JWT y roles (RBAC)**.

```mermaid
flowchart TD
    subgraph Interfaces["Clientes del Mismo Sistema"]
        Web["MedDetect Web (clients/meddetect_web)"]
        Mobile["MedDetect Móvil Flutter (clients/meddetect_mobile)"]
    end

    subgraph CapacidadesMovil["Capacidades Nativas en el Teléfono"]
        STT["Reconocimiento de Voz (speech_to_text + record/Whisper)"]
        TTS["Síntesis de Voz Español (flutter_tts)"]
        VoiceCtrl["Control Transversal + Confirmación en 2 Fases"]
        Notif["Notificaciones Android (flutter_local_notifications)"]
        Media["Cámara / Galería / Archivos (image_picker + file_picker)"]
    end

    Mobile <--> VoiceCtrl
    VoiceCtrl --> STT
    VoiceCtrl --> TTS
    Mobile <--> Notif
    Mobile <--> Media

    subgraph Servicios["Microservicios Compartidos (FastAPI)"]
        Core["Core API :8000 (JWT, RBAC, Pacientes, Consultas, Citas, Portal, Notificaciones)"]
        Vision["AI Vision :8001 (OpenCV CLAHE, 12 Patologías, Grad-CAM)"]
        VoiceSrv["Voice & NLP :8002 (Whisper, Clasificador 13 CIE-10, Intenciones, Pulmi)"]
        Ollama["Ollama LLM :11434 (Refinamiento Clínico Local)"]
    end

    subgraph Datos["Persistencia Compartida"]
        PG["PostgreSQL 16 (meddetect_db)"]
        FS["Almacenamiento (/storage/radiographs y /storage/documents)"]
    end

    Web <-->|"REST + JWT"| Core
    Web <-->|"Inferencia"| Vision
    Web <-->|"Voz / NLP"| VoiceSrv

    Mobile <-->|"REST + JWT"| Core
    Mobile <-->|"Inferencia"| Vision
    VoiceCtrl <-->|"Intenciones / Whisper / Estructura"| VoiceSrv

    Core <--> PG
    Core <--> FS
    Core <--> Vision
    VoiceSrv <-->|"Consultas autorizadas con JWT"| Core
    VoiceSrv <--> Ollama
```

---

## 2. Stack Tecnológico y Dependencias Exactas

### 2.1. Aplicación Móvil (`clients/meddetect_mobile`)
- **Framework y Lenguaje:** Flutter + Dart SDK `^3.13.5` (Material 3, motor gráfico Impeller Vulkan en Android).
- **Gestión de Estado y Navegación:**
  - `provider: ^6.1.5+1` — Inyección reactiva de sesión, repositorios y controlador global de voz.
  - `go_router: ^18.1.0` — Enrutamiento declarativo con guardias RBAC por rol.
- **Red, Seguridad y Persistencia Local:**
  - `http: ^1.6.0` — Comunicación REST con inyección automática de `Authorization: Bearer <JWT>`.
  - `shared_preferences: ^2.5.3` — Persistencia de sesión JWT y host/IP dinámica del servidor.
  - `crypto: ^3.0.6` — Cálculo de hash de integridad `SHA-256` en el teléfono antes de subir radiografías.
  - `intl: ^0.20.3` y `uuid: ^4.6.0` — Formato regional en español (`es`) e identificadores únicos.
- **Voz Multimodal (STT + Audio + TTS):**
  - `speech_to_text: ^7.0.0` — Reconocimiento nativo de voz en español en el dispositivo (baja latencia y transcripción parcial en tiempo real).
  - `flutter_tts: ^4.2.2` — Síntesis de voz hablada en español con control de velocidad y detención inmediata (*barge-in*).
  - `record: ^6.0.0` — Captura transitoria de audio (AAC/M4A 16 kHz) como respaldo clínico hacia `Whisper` (`:8002/api/v1/voice/transcribe`), con borrado inmediato del archivo temporal tras transcribir.
- **Notificaciones Reales y Archivos Nativos:**
  - `flutter_local_notifications: ^18.0.1` — Canal de notificaciones nativas Android (`meddetect_clinical_alerts`) para alertas clínicas, resultados disponibles y recordatorios de citas.
  - `image_picker: ^1.1.2` y `file_picker: ^10.1.2` — Selección de radiografías y documentos desde cámara, galería o explorador de archivos (`.PNG`, `.JPG`, `.DCM`, `.PDF`).
  - `path_provider: ^2.1.5` y `share_plus: ^10.1.4` — Exportación y compartición nativa de reportes clínicos.
- **Configuración Android/iOS:**
  - `applicationId`: `com.meddetect.mobile`, `minSdk >= 24`, `coreLibraryDesugaring` habilitado (`desugar_jdk_libs:2.1.4`), `usesCleartextTraffic="true"` para red local/USB.
  - Permisos Android declarados: `INTERNET`, `ACCESS_NETWORK_STATE`, `POST_NOTIFICATIONS`, `VIBRATE`, `RECORD_AUDIO`, `BLUETOOTH`, `BLUETOOTH_CONNECT`, `CAMERA`, `READ_MEDIA_IMAGES` y `<queries>` para `RecognitionService` y `TTS_SERVICE`.
  - Permisos iOS declarados en `Info.plist`: `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`, `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`.

### 2.2. Backend y Microservicios Compartidos (`services/`)
- **Core API (`services/core_api`, Puerto `8000`):** Python 3.11+, FastAPI, Uvicorn, SQLAlchemy ORM, Pydantic v2, `python-jose` (JWT `HS256`), `passlib[bcrypt]`, `psycopg2`, PostgreSQL 16 (`meddetect_db`).
- **AI Vision Service (`services/ai_service`, Puerto `8001`):** FastAPI, OpenCV / Pillow / NumPy (`BolivianXRayPipeline` con ecualización CLAHE), clasificador radiológico de **12 patologías respiratorias** (`VisionInferencer`) y generador real de mapas de calor **Grad-CAM**.
- **Voice & NLP Service (`services/voice_service`, Puerto `8002`):** FastAPI, `WhisperService` (`faster-whisper` / `openai-whisper` + normalización fonética médica en español), `OllamaService` (clasificador supervisado propio de **13 clases CIE-10** `MedDetect-Neumologia-13Class-Hybrid-v3.0` + reglas de negación clínica + conexión a **Ollama** en `http://127.0.0.1:11434`), `pulmi_clinical_engine` e `IntentRouterService`.

---

## 3. Usuarios, Roles, Credenciales y Matriz RBAC

Todos los usuarios se almacenan en la tabla `users` de PostgreSQL (`meddetect_db`) con contraseñas cifradas en `bcrypt`. Al iniciar sesión mediante `POST /api/v1/auth/login`, el backend entrega un **JWT** (`24h`) junto con `linked_patient_id` para cuentas de tipo paciente.

### 3.1. Cuentas Registradas en la Base de Datos

| Rol (`role`) | Nombre Completo | Correo Electrónico | Contraseña | Vínculo / Alcance |
| :--- | :--- | :--- | :--- | :--- |
| **`patient`** | Carlos Morales Vega | `paciente.carlos@meddetect.org` | `paciente123` | Vinculado dinámicamente al expediente `pat_004` (`HC-2026-0160`). |
| **`doctor`** | Dra. Camila Valenzuela | `dra.valenzuela@meddetect.org` | `doctor123` | Neumóloga (`MED-78421-CH`). Acceso clínico completo a pacientes, consultas, agenda e IA. |
| **`laboratory`** | Tec. Manuel González | `tm.gonzalez@meddetect.org` | `lab123` | Laboratorio Clínico & Bioquímica (`LAB-44120-CH`). Principalmente en Web. |
| **`laboratory`** | Dr. Alejandro Soto | `dr.soto@meddetect.org` | `radio123` | Laboratorio & Imagenología Torácica (`LAB-99210-CH`). |
| **`admin`** | Dr. Roberto Mendoza | `admin.director@meddetect.org` | `admin123` | Dirección Médica e Informática Clínica (`ADM-0012`). Auditoría y usuarios en Web. |

### 3.2. Matriz de Control de Acceso (RBAC) Verificada en Backend

| Operación / Recurso | Paciente (`patient`) | Médico (`doctor`) | Protección en Servidor (`core_api`) |
| :--- | :---: | :---: | :--- |
| Consultar propio resumen, citas, estudios y síntomas | Sí | Sí (cualquier paciente) | Paciente recibe `403 Forbidden` si solicita otro `patient_id`. |
| Registrar autoreporte de síntomas | Sí (solo propio) | Sí | Actualiza `tracking_status` y crea alerta al médico si hay gravedad. |
| Solicitar o cancelar cita médica | Sí (solo propias) | Sí (confirmar/agendar/cancelar) | Paciente no puede marcar una cita como `completed` (`403`). |
| Ver padrón completo de pacientes o dar de alta | No (`403`) | Sí | Bloqueado explícitamente por rol en `patients.py`. |
| Guardar consulta médica / observación clínica | No (`403` en terceros) | Sí | Registrado en `consultations` con `is_confirmed_by_doctor = true`. |
| Subir radiografía, ejecutar IA y convalidar Grad-CAM | Solo ver publicados | Sí (subir y firmar dictamen) | Auditoría inmutable `UPLOAD_XRAY` y `VALIDATE_AI_STUDY`. |
| Marcar notificaciones como leídas | Sí (solo propias) | Sí (solo clínicas/propias) | Filtrado estricto por `recipient_role` y `patient_id`. |

---

## 4. Diseño de Interfaz y Pantallas de la App Móvil

La interfaz móvil fue diseñada bajo un **sistema visual clínico sobrio** (`lib/core/widgets/mobile_ui_kit.dart`): fondo neutro `#F6F8FA`, tarjetas blancas `#FFFFFF` con borde fino `#E4E9F0`, tipografía principal azul marino oscuro `#11263A`, acento único verde clínico `#0F766E`, estados semánticos discretos (verde/ámbar/rojo) y diseño 100 % adaptable sin desbordamientos (`RenderFlex overflow`) en pantallas de teléfono estrechas.

### 4.1. Acceso y Configuración de Red (`LoginScreen`)
- **Archivo:** `lib/features/auth/presentation/login_screen.dart`
- **Funcionalidades:**
  - Inicio de sesión autenticado con correo y contraseña contra `POST /api/v1/auth/login`.
  - Persistencia segura de sesión (`SharedPreferences`) con restauración automática al reabrir la app y cierre limpio de sesión (`logout()`).
  - Accesos rápidos para rellenar credenciales de **Paciente** o **Médico** durante pruebas.
  - **Configurador de Servidor** (ícono de engranaje en la esquina superior derecha): permite cambiar entre puente USB (`127.0.0.1`), Wi-Fi LAN (`192.168.x.x`) o emulador Android (`10.0.2.2`) y probar en vivo la salud de `:8000/health` antes de iniciar sesión.

---

### 4.2. Perfil PACIENTE — 5 Pestañas Esenciales

Todas las pantallas del paciente están envueltas en `PatientScaffold` (`patient_scaffold.dart`) con barra inferior de 5 pestañas (**Inicio**, **Citas**, **Síntomas**, **Estudios**, **Perfil**), campana de notificaciones con contador real de no leídas, soporte de escalado tipográfico accesible (`fontSizeScale`) y botón flotante discreto de **Control por Voz**.

#### 1. Inicio (`/patient/home` — `patient_home_screen.dart`)
- Saludo personalizado con nombre real desde PostgreSQL, número de ficha clínica y estado actual de evolución.
- **Tarjeta de Próxima Cita:** fecha, hora, médico tratante, motivo y estado (`Confirmada` / `Solicitada`), con botón **"Recordarme"** que dispara de inmediato un recordatorio real en la bandeja de notificaciones de Android.
- **Acciones rápidas (2×2):** acceso en un toque a *Registrar síntomas*, *Mis estudios*, *Centros y guía respiratoria* y *Control por voz*.
- **Notificaciones recientes:** últimas 3 alertas desde PostgreSQL; al tocar una se marca como leída y abre la sección correspondiente.
- Soporta gesto *pull-to-refresh* para sincronizar portal, citas y notificaciones.

#### 2. Citas y Recordatorios (`/patient/appointments` — `patient_appointments_screen.dart`)
- Botón **Solicitar Cita** (abre hoja modal con motivo, modalidad *Presencial / Telemedicina*, selector nativo de fecha y hora, y **diálogo de confirmación obligatorio** antes de guardar en `POST /api/v1/appointments`).
- Botón **Por voz** para iniciar el flujo conversacional *"Quiero solicitar una cita"*.
- Tarjeta destacada de próxima cita con botón de lectura en voz alta (TTS).
- Listado histórico y próximo de citas con opción **Cancelar cita** (con confirmación explícita).

#### 3. Síntomas y Evolución (`/patient/evolution` — `patient_evolution_screen.dart`)
- Formulario móvil rápido en una sola vista:
  - Chips táctiles seleccionables (*Tos seca, Tos con flema, Dolor de garganta, Falta de aire, Sibilancias, Fiebre, Opresión en el pecho, Cansancio*).
  - Deslizador de intensidad percibida (`1` a `10` EVA).
  - Selector de disnea en escala clínica **mMRC** (`0` a `4`).
  - Selector segmentado de evolución (*Mejor / Estable / Peor*) y campo de observaciones opcionales.
  - Botón **Guardar registro** con diálogo de confirmación previa que persiste en `POST /api/v1/portal/patient/{id}/symptom-logs`, actualiza `tracking_status` del paciente en PostgreSQL, dispara notificación local de confirmación y genera automáticamente una **alerta clínica al médico** si hay fiebre, `mMRC >= 3` o intensidad `>= 7`.
- Botón de micrófono en la barra superior para dictar síntomas paso a paso por voz.
- Historial cronológico de autoreportes sincronizado con PostgreSQL.

#### 4. Estudios e Informes (`/patient/studies` — `patient_studies_screen.dart`)
- Lista de exámenes publicados desde PostgreSQL (`image_studies` de `pat_004`, incluyendo `std_rx_004` con radiografía y Grad-CAM reales servidos desde `/media/radiographs/...`) y documentos clínicos PDF (`patient_documents`).
- Al tocar un estudio se abre un **visor móvil interactivo**:
  - Zoom táctil con pellizco (`InteractiveViewer` hasta `4x`) sobre la radiografía real.
  - Interruptor **Mostrar mapa de calor IA (Grad-CAM)** para alternar entre placa normalizada y superposición térmica.
  - Informe médico validado y explicación en lenguaje claro.
  - Botón **Escuchar informe en voz alta** (síntesis TTS en español).

#### 5. Perfil, Notificaciones, Centros y Privacidad
- **Perfil (`/patient/profile` — `patient_profile_screen.dart`):** Ficha resumida del paciente, ajuste deslizable de **Tamaño de texto (95 % – 130 %)**, botón **Cerrar sesión** y accesos ordenados a:
  - **Notificaciones (`/patient/notifications` — `patient_notifications_screen.dart`):** Bandeja completa desde `/api/v1/notifications`, botón **Leer todas**, botón **Probar** para disparar una notificación real en Android al instante y navegación directa por aviso.
  - **Centros de salud y guía respiratoria (`/patient/centers` — `patient_centers_education_screen.dart`):** Dos pestañas con buscador y lectura por voz:
    1. *Centros de Salud:* establecimientos respiratorios y urgencias (filtro *Solo Urgencias 24/7*, dirección, horarios, teléfonos, disponibilidad de Rayos X y Espirometría, aviso SAMU `131`).
    2. *Educación Respiratoria:* guías validadas sobre *Asma, EPOC, Neumonía, Técnica de Inhalador y Signos de Alarma*.
  - **Mi historial médico (`/patient/health`)** y **Privacidad y consentimiento de voz (`/patient/privacy`)**: permite activar o desactivar el consentimiento `cns_03` de uso del micrófono.

---

### 4.3. Perfil MÉDICO — 5 Pestañas Esenciales

Todas las pantallas del médico están envueltas en `AppScaffold` (`app_scaffold.dart`) con barra inferior de 5 pestañas (**Inicio**, **Pacientes**, **Agenda**, **Consulta**, **Estudios**) y el botón flotante de **Control Clínico por Voz**.

#### 1. Inicio Clínico (`/dashboard` — `clinical_dashboard_screen.dart`)
- Identificación del médico autenticado e institución, con botón de cierre de sesión.
- **4 indicadores reales en vivo desde PostgreSQL (2×2):** *Pacientes*, *Alertas activas*, *IA por convalidar* y *Citas en agenda*.
- **Atención prioritaria:** lista directa de pacientes con alerta sintomática o en tratamiento activo para abrir su ficha en un toque.
- **Próximas citas:** resumen inmediato de la agenda con salto directo al paciente o a la agenda completa.

#### 2. Pacientes y Ficha Clínica Móvil (`/patients` y `/patients/:id`)
- **Lista de Pacientes (`patient_list_screen.dart`):** Buscador instantáneo por nombre, RUT o número de ficha contra PostgreSQL; tarjetas limpias con edad, ficha y estado de seguimiento.
- **Ficha Clínica Móvil (`patient_detail_screen.dart`):**
  - Vincula automáticamente `activeDoctorPatientId` en `GlobalVoiceController` para responder comandos contextuales como *"Muéstrame su evolución de los últimos 30 días"* o *"Agrega una observación"*.
  - Botón **Escuchar resumen clínico** (TTS).
  - Cabecera compacta con edad, sexo, ficha, estado y factores de riesgo (*EPOC, Asma, Tabaquismo, HTA, Diabetes*).
  - **3 pestañas móviles:**
    1. *Consultas:* historial real desde `/api/v1/consultations` + acceso rápido a registrar nueva observación.
    2. *Evolución:* autoreportes de síntomas registrados por el paciente desde el móvil (`patient_symptom_logs`) con EVA, mMRC y notas.
    3. *Estudios:* radiografías del paciente con estado de validación IA.

#### 3. Agenda Médica (`/doctor/agenda` — `doctor_agenda_screen.dart`)
- Filtros rápidos: *Todas*, *Hoy*, *Esta semana* y *Solicitudes pacientes*.
- Botón **Agendar Control** (hoja modal para elegir paciente real, motivo, fecha y hora -> `POST /api/v1/appointments`, enviando notificación al paciente).
- Acciones en cada tarjeta: **Abrir Ficha** y **Confirmar Cita** (cambia solicitudes pendientes a `confirmed` en PostgreSQL).
- Botón superior para escuchar el resumen hablado de la agenda y botón **Consultar voz**.

#### 4. Consulta y Dictado Clínico (`/consultation/live` — `live_consultation_screen.dart`)
- Selector de paciente real desde PostgreSQL (preselecciona el paciente activo si viene desde su ficha).
- **Módulo de Dictado Clínico (Whisper + Clasificador CIE-10 + Ollama):**
  - Botón **Dictar / Detener** con reconocimiento nativo en español y edición libre del texto transcrito.
  - Botón **Estructurar IA**: envía el dictado a `POST :8002/api/v1/voice/structure`, ejecutando el clasificador supervisado de 13 patologías CIE-10 y Ollama (si hay modelo cargado), rellenando automáticamente *Motivo*, *SatO2*, *Temperatura*, *Examen físico*, *Impresión diagnóstica* y *Plan terapéutico*, e indicando el motor utilizado.
- Botón **Confirmar y guardar consulta** con diálogo de confirmación explícita que guarda la consulta finalizada en PostgreSQL (`POST /api/v1/consultations`).

#### 5. Estudios e IA Radiológica (`/ai-analysis` — `ai_analysis_screen.dart`)
- **Pestaña 1 — Estudios registrados:** lista en vivo de `GET /api/v1/studies` con badge *Pendiente* o *Validado*. Al tocar un estudio se abre la hoja de **Convalidación Médica Obligatoria**:
  - Visor táctil con zoom (`InteractiveViewer`) e interruptor **Superposición Grad-CAM (IA)**.
  - Selector facultativo **Convalidar IA / Refutar IA** y campo de dictamen médico.
  - Botón **Confirmar y firmar dictamen** → `POST /api/v1/studies/{id}/validate` (queda auditado y visible al paciente).
- **Pestaña 2 — Analizar nueva RX:** selector de paciente + carga real desde **Galería**, **Cámara** o **Explorador de archivos (`.PNG`, `.JPG`, `.DCM`)** → ejecuta inferencia real en `POST :8001/api/v1/inference/analyze` y guarda estudio, hash `SHA-256`, imagen normalizada y mapa Grad-CAM en `POST :8000/api/v1/studies/upload`.

---

## 5. Sistema Transversal de Control por Voz y Seguridad

### 5.1. Pipeline Multimodal Completo
1. **Activación explícita:** El usuario pulsa el botón flotante de micrófono (sin grabación encubierta permanente en segundo plano).
2. **Validación de sesión y consentimiento:** `GlobalVoiceController` verifica que exista sesión autenticada (`AuthProvider.isAuthenticated`) y que el consentimiento `cns_03` esté activo.
3. **Reconocimiento de voz (STT — `speech_service_mobile.dart`):**
   - Motor primario: `speech_to_text` nativo del teléfono con detección automática de español (`es_BO`, `es_MX`, `es_CL`, `es_ES`, `es_CO`, `es_AR`, `es_US`) y streaming de texto parcial en pantalla.
   - Respaldo automático: si el dispositivo no cuenta con STT nativo, graba un clip transitorio con `record`, lo envía a `POST :8002/api/v1/voice/transcribe` (`WhisperService`) y borra inmediatamente el archivo temporal del dispositivo.
4. **Interpretación de lenguaje natural (NLU Híbrido):**
   - *Nivel rápido local (`LocalSpanishIntentEngine`):* resuelve en `<15 ms` emergencias vitales, navegación directa (*"volver atrás"*, *"ir al inicio"*, *"abrir mis citas"*) y controles de diálogo (*"confirmar"*, *"cancelar"*).
   - *Nivel semántico en backend (`POST :8002/api/v1/voice/command-intent` — `IntentRouterService`):* interpreta expresiones naturales en español, consulta datos autorizados de PostgreSQL reenviando el `Authorization: Bearer <JWT>` del usuario y administra diálogos multi-turno (*slot-filling*).
5. **Respuesta visual + hablada (TTS):** Muestra el resultado en pantalla y lo comunica con `flutter_tts` en español, con botones para **Silenciar**, **Detener**, **Repetir** y **Corregir texto**.

### 5.2. Catálogo de Comandos Naturales Soportados

#### Comandos Generales y de Control
- `"Ir al inicio"`, `"Volver atrás"`, `"Volver a la pantalla anterior"`.
- `"Confirmar"`, `"Sí, confirmo"`, `"Cancelar"`, `"Cancelar operación"`.

#### Comandos del Perfil Paciente
- **Navegación:** `"Abrir mi perfil"`, `"Mostrar mis notificaciones"`, `"Ir a mis citas"`, `"Abrir mi historial médico"`, `"Ver mis documentos"`, `"Buscar un centro de salud"`.
- **Consultas:** `"¿Cuándo es mi próxima cita?"`, `"¿Tengo notificaciones pendientes?"`, `"Muéstrame mis últimos síntomas"`, `"¿Cómo va mi evolución?"`, `"Mostrar el resultado de mi último estudio"`, `"Información sobre el asma / EPOC / inhaladores"`.
- **Flujos guiados multi-turno con confirmación:**
  - *Registro de síntomas:* `"Quiero registrar mis síntomas"` → sistema pregunta síntomas → `"Tengo tos y dolor de garganta desde hace tres días"` → sistema pregunta intensidad → `"La tos es moderada"` → muestra **tarjeta resumen editable** → `"¿Confirmas?"` → al confirmar guarda en PostgreSQL.
  - *Solicitud de cita:* `"Quiero solicitar una cita"` → sistema pregunta motivo y preferencia → muestra resumen editable → exige confirmación antes de enviar.
  - *Acciones:* `"Marcar notificaciones como leídas"` → solicita confirmación explícita.

#### Comandos del Perfil Médico
- **Navegación y Agenda:** `"Ir a mis pacientes"`, `"Abrir la agenda"`, `"¿Qué citas tengo esta semana?"`, `"Muéstrame las alertas pendientes"`, `"Abrir estudios / análisis IA"`.
- **Búsqueda y consulta de ficha:** `"Busca a Rosa Fuentes"` → sistema confirma coincidencia y pregunta `"¿Deseas abrir su ficha?"` → `"Sí"` → abre `/patients/{id}` y fija paciente activo → `"Muéstrame su evolución de los últimos treinta días"`.
- **Dictado clínico protegido:** `"Agrega una observación a la consulta"` → médico dicta hallazgos → sistema estructura signos vitales e impresión CIE-10 y presenta **tarjeta de revisión editable** → requiere confirmación explícita antes de guardar en `consultations`.

### 5.3. Medidas de Seguridad y Privacidad
1. **Voz ≠ Autenticación:** La voz nunca inicia sesión ni omite credenciales; sin JWT válido el controlador bloquea cualquier comando.
2. **Confirmación en Dos Fases (`Two-Step Commit`):** Ninguna mutación clínica o administrativa (`create_symptom_log`, `create_appointment`, `mark_notifications_read`, `save_doctor_observation`) se ejecuta por interpretación automática del NLP; siempre se presenta `PendingVoiceConfirmation` editable con botones **Cancelar** y **Confirmar**.
3. **Detección prioritaria de urgencias vitales:** Frases como *"no puedo respirar"*, *"asfixia"*, *"labios morados"*, *"dolor opresivo en el pecho"* o *"tos con sangre"* interrumpen cualquier flujo y emiten alerta inmediata de derivación a Urgencias (`131`).
4. **Privacidad del micrófono y auditoría:** Captura únicamente bajo activación del usuario, eliminación inmediata de audios temporales y registro en `audit_logs` indicando el canal (`mobile_voice_confirmed`).

---

## 6. Notificaciones y Recordatorios Reales (`LocalNotificationService`)

- **Archivo:** `lib/core/services/local_notification_service.dart`
- **Canal Android:** `meddetect_clinical_alerts` (*Alertas y Recordatorios MedDetect*, importancia alta).
- **Permisos:** Solicitud automática en tiempo de ejecución de `POST_NOTIFICATIONS` en Android 13–16.
- **Funcionamiento sincronizado con PostgreSQL:**
  - Al iniciar sesión se activa una sincronización periódica (cada 45 s) y al refrescar pantallas contra `GET /api/v1/notifications?unread_only=true`.
  - Cada notificación no entregada previamente en el dispositivo se muestra en la barra del sistema Android (sin duplicar avisos ya notificados).
  - **Eventos que disparan notificaciones reales:**
    1. *Paciente registra síntomas de alerta (`fiebre`, `mMRC >= 3` o `EVA >= 7`)* → PostgreSQL crea alerta para el médico y el paciente recibe confirmación local.
    2. *Paciente solicita una cita* → PostgreSQL notifica al médico; *Médico agenda una cita* → PostgreSQL notifica al paciente.
    3. *Recordatorio manual:* Botón **Recordarme** en la tarjeta de próxima cita y botón **Probar** en Notificaciones.

---

## 7. Base de Datos Compartida (`meddetect_db` en PostgreSQL)

Todas las tablas residen en la misma instancia PostgreSQL (`localhost:5432/meddetect_db`, con fallback SQLite solo si PostgreSQL no está disponible) y se inicializan de forma idempotente en `services/core_api/src/main.py` e `init_db.py`:

| Tabla | Propósito | Compartida Web + Móvil |
| :--- | :--- | :---: |
| `users` | Cuentas autenticadas (`id`, `email`, `hashed_password`, `role`, `institution`, `medical_license`, `is_active`). | Sí |
| `patients` | Padrón de pacientes (`medical_record_number`, `national_id`, datos demográficos, factores de riesgo respiratorio, `tracking_status`). | Sí |
| `consultations` | Consultas médicas estructuradas (motivo, síntomas JSON, signos vitales, examen físico, impresión CIE-10, plan, `is_confirmed_by_doctor`). | Sí |
| `image_studies` | Estudios radiológicos (`file_path`, `gradcam_heatmap_path`, `sha256_hash`, hallazgo IA, confianza y convalidación médica). | Sí |
| `lab_orders` | Órdenes de laboratorio clínico, parámetros, timeline y validación técnica. | Sí |
| `lab_incidents` | Incidencias operativas de laboratorio y su resolución. | Sí |
| `patient_symptom_logs` | Bitácora evolutiva de síntomas del paciente (`dyspnea_mmrc`, `intensity_score`, `cough_level`, `fever_present`, `perceived_evolution`, `notes`, `source`). | Sí |
| `patient_documents` | Informes PDF y documentos aportados almacenados en `./storage/documents/`. | Sí |
| `appointments` | Citas médicas (`patient_id`, `doctor_id`, `scheduled_at`, `reason`, `modality`, `status`, `channel`). | Sí |
| `app_notifications` | Notificaciones y alertas persistentes (`recipient_role`, `patient_id`, `title`, `message`, `category`, `target_route`, `is_read`). | Sí |
| `audit_logs` | Trazabilidad inmutable de logins, altas, consultas, citas, validaciones IA y lecturas de notificaciones. | Sí |

---

## 8. Catálogo Completo de Endpoints REST

### Core API (`http://<HOST>:8000/api/v1`)
- **Salud:** `GET /health`
- **Autenticación:** `POST /auth/login`, `POST /auth/token`, `GET /auth/me`
- **Pacientes:** `GET /patients`, `POST /patients`, `GET /patients/{id}`, `PUT /patients/{id}`, `DELETE /patients/{id}`
- **Consultas:** `GET /consultations`, `GET /consultations/{id}`, `POST /consultations`
- **Citas y Agenda:** `GET /appointments`, `POST /appointments`, `PUT /appointments/{id}`
- **Notificaciones:** `GET /notifications`, `PUT /notifications/{id}/read`, `PUT /notifications/read-all`
- **Catálogos Móviles:** `GET /catalog/health-centers`, `GET /catalog/respiratory-education`
- **Estudios Radiológicos:** `GET /studies`, `GET /studies/{id}`, `POST /studies/upload`, `POST /studies/record-analysis`, `POST /studies/{id}/validate`
- **Portal del Paciente:** `GET /portal/patient/{id}/summary`, `PUT /portal/patient/{id}/profile`, `GET/POST /portal/patient/{id}/symptom-logs`, `GET/POST /portal/patient/{id}/documents`
- **Laboratorio y Admin:** `GET/POST/PUT /lab-orders`, `GET/POST/PUT /lab-orders/incidents`, `GET /admin/metrics`, `GET/POST /admin/audit-logs`, `GET/POST/PUT /admin/users`
- **Archivos Estáticos Compartidos:** `/media/radiographs/*` y `/media/documents/*`

### AI Vision Service (`http://<HOST>:8001/api/v1`)
- `GET /health`
- `GET /inference/catalog-12` — Catálogo de 12 patologías respiratorias.
- `POST /inference/analyze` — Preprocesamiento CLAHE + inferencia radiológica + Grad-CAM base64.
- `POST /inference/predict` y `POST /inference/gradcam` — Inferencia multipart y mapa térmico PNG.

### Voice & NLP Service (`http://<HOST>:8002/api/v1`)
- `GET /health`
- `POST /voice/transcribe` — Transcripción ASR (`WhisperService`) + estructuración clínica.
- `POST /voice/structure` — Extracción de entidades, signos vitales, 13 clases CIE-10 e impresión/plan (con enriquecimiento Ollama si está activo).
- `POST /voice/command-intent` — Orquestador de intenciones naturales en español y diálogos multi-turno para Paciente y Médico.
- `POST /voice/doctor-assistant` y `POST /voice/pulmi-assistant` — Asistentes conversacionales clínicos conectados en vivo a `:8000`.
- `GET /voice/model-metrics` y `POST /voice/train-model` — Métricas y reentrenamiento del clasificador CIE-10.

---

## 9. Estructura de Archivos Clave en `clients/meddetect_mobile`

```text
clients/meddetect_mobile/
├── android/app/
│   ├── build.gradle.kts                 # applicationId com.meddetect.mobile, minSdk 24, desugaring
│   └── src/main/AndroidManifest.xml     # Permisos Micrófono, Notificaciones, Cámara, TTS/STT queries
├── ios/Runner/Info.plist                # Permisos iOS de micrófono, voz, cámara y galería
├── lib/
│   ├── main.dart                        # Inicializa ApiConfig y LocalNotificationService
│   ├── app/
│   │   ├── app.dart                     # MultiProvider global (Auth, Portal, Citas, Catálogo, Voz)
│   │   └── router/                      # app_router.dart y route_names.dart con guardias RBAC
│   ├── core/
│   │   ├── config/api_config.dart       # Host dinámico (USB 127.0.0.1 / Wi-Fi LAN / Emulador 10.0.2.2)
│   │   ├── constants/api_endpoints.dart # Todos los endpoints + resolveMediaUrl()
│   │   ├── network/api_client.dart      # Cliente HTTP con Bearer JWT
│   │   ├── services/
│   │   │   ├── speech_service.dart & speech_service_mobile.dart # STT + Whisper fallback + TTS
│   │   │   ├── local_notification_service.dart                  # Notificaciones reales Android/iOS
│   │   │   └── clinical_report_printer.dart                     # Exportación/compartición móvil
│   │   ├── voice/
│   │   │   ├── voice_command_models.dart        # Estados y PendingVoiceConfirmation
│   │   │   ├── local_spanish_intent_engine.dart # Parser local rápido + fallback español
│   │   │   ├── global_voice_controller.dart     # Controlador transversal + seguridad 2 pasos
│   │   │   └── global_voice_overlay.dart        # Botón flotante y panel modal limpio
│   │   └── widgets/
│   │       ├── mobile_ui_kit.dart       # Paleta clínica sobria, CleanCard, StatusPill, EmptyBox
│   │       └── app_scaffold.dart        # Shell móvil de 5 pestañas para Médico
│   └── features/
│       ├── auth/                        # LoginScreen limpio, AuthProvider con persistencia JWT
│       ├── appointments/                # AppointmentsRepository sincronizado con PostgreSQL
│       ├── catalog/                     # CatalogRepository (centros de salud y educación)
│       ├── dashboard/                   # ClinicalDashboardScreen móvil
│       ├── patients/                    # PatientListScreen y PatientDetailScreen (3 pestañas)
│       ├── consultation/                # DoctorAgendaScreen y LiveConsultationScreen (dictado IA)
│       ├── ai_analysis/                 # AiAnalysisScreen (RX + Grad-CAM + convalidación)
│       └── patient_portal/              # PatientScaffold + Home, Citas, Síntomas, Estudios, Perfil, Notif, Centros
└── test/
    ├── voice_security_and_intent_test.dart # Pruebas de seguridad, emergencias y multi-turno
    └── widget_test.dart                    # Prueba de renderizado limpio del Login móvil
```

---

## 10. Guía Rápida de Ejecución, Despliegue y Pruebas

### 10.1. Iniciar los Microservicios Compartidos (en el PC)
1. **Ollama (opcional para refinamiento LLM local):** `ollama serve` (puerto `11434`).
2. **Core API + PostgreSQL:** `.\scripts\run_core_api.ps1` (puerto `8000`).
3. **AI Vision Service:** `.\scripts\run_ai_service.ps1` (puerto `8001`).
4. **Voice & NLP Service:** `.\scripts\run_voice_service.ps1` (puerto `8002`).

### 10.2. Ejecutar en Celular Android Conectado por USB (Recomendado)
1. Activar túnel USB para evitar bloqueos de firewall de Windows:
   ```powershell
   adb reverse tcp:8000 tcp:8000
   adb reverse tcp:8001 tcp:8001
   adb reverse tcp:8002 tcp:8002
   ```
2. Instalar y ejecutar en vivo:
   ```powershell
   .\scripts\run_mobile.ps1 -HostIp 127.0.0.1
   ```
3. **Sin cable (por Wi-Fi local):** Ejecutar `.\scripts\run_mobile.ps1 -HostIp <IP_LAN_DEL_PC>` o cambiar la IP directamente desde el ícono de ajustes en la pantalla de Login.

### 10.3. Pruebas y Compilación Verificadas
- **Pruebas automatizadas Flutter:** `flutter test` en `clients/meddetect_mobile` → **5/5 aprobadas** (bloqueo de voz sin sesión, detección de emergencias, flujo multi-turno de síntomas con confirmación obligatoria, dictado médico con confirmación obligatoria y carga limpia del Login).
- **Compilación Android:** `flutter build apk --debug --dart-define=MEDDETECT_HOST=127.0.0.1` → APK generado en `clients/meddetect_mobile/build/app/outputs/flutter-apk/app-debug.apk`.
- **Repositorio Git:** Subido a `https://github.com/erikaVeramendi/MedDetectApp.git` (rama `main`), manteniendo `upstream` (`MedDetect.git`) con `push` deshabilitado para proteger la plataforma web original.si
