# MedDetect Respiratorio — Módulo del Paciente
## Especificación Funcional y Técnica Revisada

> **Propósito del Documento:** Especificación oficial completa del Módulo del Paciente para la plataforma MedDetect Respiratorio. Define las reglas de acceso, matriz de publicación, pantallas, flujos funcionales, requisitos técnicos, asistente virtual MedDetect con avatar integrado y criterios de aceptación.

---

## 1. Regla de Acceso a Documentos y Estudios

Hay que distinguir con total claridad tres conceptos en el ciclo de vida de la información:
1. **Tener un documento en el expediente:** Significa que el sistema lo almacena o lo relaciona con el paciente.
2. **Tener permiso para consultarlo:** Significa que el paciente puede acceder a ese contenido.
3. **Estar publicado para el paciente:** Significa que el documento ya pasó por el proceso necesario para mostrarse en su portal.

> [!IMPORTANT]
> **Principio de Publicación Controlada:**  
> No son lo mismo. Un documento puede existir en el sistema sin estar disponible para el paciente. Un resultado en procesamiento, una nota médica interna o un análisis preliminar de IA no son visibles para el paciente hasta su debida autorización y publicación.

### ¿Quién decide qué puede ver?
- **El médico:** Será el responsable clínico de decidir qué información clínica corresponde publicar para el paciente, dentro de las políticas de la institución.
- **El laboratorio:** Será responsable de registrar y validar los resultados según sus permisos y procedimientos.
- **El sistema:** Aplicará esas reglas y verificará los permisos antes de mostrar cualquier información en el backend y la interfaz.
- **El administrador:** Configurará usuarios, roles y reglas técnicas, pero **no podrá** cambiar por sí solo un resultado clínico ni sustituir la autorización profesional.

---

## 2. Matriz de Acceso a Documentos y Estudios

Esta es la regla funcional oficial implementada en MedDetect:

| Información | ¿Puede verla el paciente? | Condición de Acceso |
| :--- | :---: | :--- |
| **Estudio solicitado** | **Sí**, su estado básico | El estudio está vinculado correctamente a su expediente. |
| **Imagen médica original** | **No automáticamente** | Debe estar autorizada para consulta por el paciente. |
| **Análisis de IA** | **No automáticamente** | Debe cumplir el proceso de revisión médica y publicación definido. |
| **Informe de laboratorio** | **Sí**, cuando esté publicado | Debe estar validado según el procedimiento aplicable y autorizado para su publicación. |
| **Informe médico** | **Sí**, cuando esté publicado | El médico autoriza su publicación al paciente. |
| **Diagnóstico registrado** | **No automáticamente** | El profesional determina qué información se publica y cuándo. |
| **Notas internas del médico** | **No** | Son contenido interno estricto, salvo información que se convierta en contenido publicable mediante el proceso correspondiente. |
| **Documentos de otros profesionales** | **No automáticamente** | Deben estar autorizados para ese paciente. |
| **Documento subido por el propio paciente** | **Puede consultar su archivo y estado** | Solo dentro de su cuenta; la validación clínica es independiente. |
| **Documentos administrativos** | **Según el tipo** | Solo los que le correspondan y estén autorizados. |
| **Resultados corregidos** | **Sí**, cuando se publique la versión corregida | Se conserva la trazabilidad íntegra de la corrección y versiones previas. |

### Flujo: ¿Qué sucede cuando el médico autoriza un estudio?
```mermaid
flowchart LR
    A[1. Registro en Lab o Informe] --> B[2. Validación Técnica]
    B --> C[3. Revisión Médica / Profesional]
    C --> D[4. Autorización de Publicación]
    D --> E[5. Visible en 'Mis estudios' + Notificación]
```

1. El laboratorio registra el resultado o se incorpora el informe.
2. Se realiza la validación técnica correspondiente.
3. El profesional revisa la información cuando el flujo lo requiere.
4. Se autoriza la publicación para el paciente.
5. El documento aparece en "Mis estudios" y se genera una notificación al paciente.

> [!NOTE]
> **Precisión importante sobre Laboratorios:**  
> Se separa la validación técnica del resultado de la autorización de publicación al paciente. Si la institución establece que un resultado validado puede publicarse automáticamente según su política, el sistema aplica esa regla configurable. La autorización queda registrada con usuario, fecha, elemento publicado y motivo.

---

## 3. Organización Definitiva del Módulo del Paciente

El paciente cuenta con **10 secciones principales** en su menú:

1. **Inicio:** Resumen de información clínica, pendientes y accesos rápidos.
2. **Mi perfil:** Datos personales autorizados, contacto y preferencias.
3. **Mi salud:** Información clínica autorizada, antecedentes, alergias y función respiratoria.
4. **Mis consultas:** Consultas e indicaciones publicadas por sus facultativos.
5. **Mis estudios:** Estudios, imágenes e informes disponibles y autorizados.
6. **Mi evolución:** Registro y seguimiento longitudinal de síntomas respiratorios.
7. **Mis documentos:** Documentos propios, subidos y autorizados por la institución.
8. **Notificaciones:** Avisos, novedades e informes publicados.
9. **Privacidad y seguridad:** Consentimientos, sesiones activas y derechos de datos.
10. **Ayuda y accesibilidad:** Tutoriales, soporte, preguntas frecuentes y ajustes de accesibilidad.

### Asistente MedDetect — Botón Flotante
- Acceso transversal permanente por **texto y voz**, sin ocupar una sección independiente del menú ni una pantalla de avatar aislada.
- Se abre desde cualquier sección en un **panel flotante interactivo**, con opción de minimizar o expandir a modo completo.

---

## 4. Definición Detallada de Cada Pantalla

### Pantalla 0. Inicio de Sesión y Registro
- **Objetivo:** Permitir que el paciente acceda de forma segura y amigable a su cuenta.
- **Componentes:**
  - Logotipo institucional de MedDetect Respiratorio.
  - Correo o identificador de acceso (RUT/DNI/Email).
  - Contraseña con visibilidad alternable.
  - Botón de inicio de sesión seguro.
  - Recuperación de contraseña y enlace de ayuda.
  - Registro o activación de cuenta por invitación institucional verificada.
  - Enlaces a política de privacidad y condiciones de uso.
  - Mensajes de error claros y estados de cuenta (activa, pendiente de verificación, bloqueada, etc.).

### Pantalla 1. Inicio (Dashboard del Paciente)
- **Objetivo:** Ofrecer un resumen claro y acogedor de la situación del paciente.
- **Elementos:**
  - Saludo personalizado y nombre del paciente.
  - Accesos rápidos a estudios, evolución y consultas.
  - Tarjetas de estado con información veraz:
    - *Mis estudios:* "Tienes un informe disponible" o "Estudio en revisión".
    - *Mi evolución:* "Tienes un registro de seguimiento pendiente".
    - *Mis documentos:* "Se ha publicado un documento nuevo".
    - *Mis consultas:* "Última consulta registrada el [fecha]".
  - Notificaciones recientes y botón flotante permanente del Asistente MedDetect.

### Pantalla 2. Mi Perfil
- **Objetivo:** Consultar y administrar datos personales autorizados y preferencias.
- **Secciones:**
  - Datos personales (Nombre, RUT/DNI, fecha de nacimiento, sexo).
  - Datos de contacto (Teléfono, correo electrónico, dirección).
  - Preferencias de idioma y notificaciones (Email, SMS, Portal).
  - Preferencias de accesibilidad (Tamaño de fuente, contraste alto, lector).
  - Configuración de voz del asistente (Velocidad, tono, confirmación previa).
  - Cambio de contraseña y sesiones activas con cierre remoto.
  - Solicitud de corrección de datos personales oficiales.

### Pantalla 3. Mi Salud
- **Objetivo:** Presentar información clínica personal autorizada para consulta.
- **Contenido:**
  - Ficha general del expediente vinculado.
  - Antecedentes respiratorios publicados (Asma, tabaquismo, etc.).
  - Alergias registradas y verificadas.
  - Indicaciones médicas y fármacos activos.
  - Trazabilidad y procedencia de cada dato:
    - *Declarado por el paciente*
    - *Registrado por un profesional*
    - *Validado por el laboratorio*
    - *Generado por proceso de IA*
  - Sin inferencias inventadas: los datos no disponibles se marcan como "Sin información registrada".

### Pantalla 4. Mis Consultas
- **Objetivo:** Consultar el contenido que el profesional facultativo haya publicado.
- **Lista y Detalle:**
  - Fecha, profesional tratante e institución.
  - Resumen de atención publicado.
  - Síntomas registrados y compartidos.
  - Indicaciones, recomendaciones y medicamentos autorizados.
  - Estudios relacionados y próximos pasos indicados.
  - Solicitud de aclaración o corrección si detecta discrepancias.

### Pantalla 5. Mis Estudios
- **Objetivo:** Mostrar los estudios vinculados y permitir acceso a los autorizados.
- **Lista:** Código de estudio, tipo (RX Tórax, Espirometría, Gasometría), fecha, procedencia, estado visible al paciente y disponibilidad.
- **Estados Visibles al Paciente:**
  - *Solicitado*
  - *Pendiente de realización o recepción*
  - *En procesamiento*
  - *En revisión profesional*
  - *Informe disponible*
  - *Observado / Con observaciones*
- **Detalle de Estudio:**
  - Datos generales del estudio y equipo.
  - Visor de imagen médica autorizada con controles de zoom, desplazamiento y brillo.
  - Informe médico publicado y resultados de laboratorio validados.
  - Análisis de IA autorizado para consulta con explicabilidad Grad-CAM y explicación en lenguaje sencillo.
  - Botón de descarga de informe en PDF.
  - Acceso directo al Asistente MedDetect: "Explícame este informe".

### Pantalla 6. Mi Evolución
- **Objetivo:** Registrar síntomas y cambios para el seguimiento médico continuo.
- **Formulario de Registro:**
  - Fecha y hora del registro.
  - Síntomas respiratorios (Tos, disnea, dolor torácico, fatiga, expectoración).
  - Escala validada de intensidad (Escala mMRC y analógica 0-10).
  - Evolución percibida (Mejor, igual, peor).
  - Observaciones personales y dictado por voz opcional.
  - Guardar borrador, revisar y confirmar antes de enviar al expediente.
- **Historial Evolutivo:**
  - Registros cronológicos con estado de revisión por el médico tratante.
  - Gráfico evolutivo de síntomas e intensidad a lo largo del tiempo.

### Pantalla 7. Mis Documentos
- **Objetivo:** Concentrar documentos distinguiendo archivos propios de los emitidos por la institución.
- **Categorías Claras:**
  1. *Documentos publicados:* Informes clínicos, certificados y recetas autorizadas.
  2. *Mis archivos enviados:* Documentos o estudios previos aportados por el paciente.
  3. *Documentos en revisión:* Archivos en proceso de validación técnica o clínica.
- **Funcionalidades:** Previsualización, descarga protegida y subida de archivos con aviso legal de no sustitución de consulta de urgencia.

### Pantalla 8. Notificaciones
- **Objetivo:** Mantener informado al paciente sobre novedades relevantes de su salud.
- **Tipos:** Informe publicado, documento corregido, nueva indicación disponible, seguimiento solicitado, aviso de seguridad institucional.
- **Funciones:** Visualizar, marcar como leída, filtrar y acceso en 1 clic al contenido autorizado.
- **Privacidad:** No expone diagnósticos sensibles en notificaciones externas.

### Pantalla 9. Privacidad y Seguridad
- **Objetivo:** Ofrecer control, transparencia y soberanía sobre los datos personales.
- **Funciones:**
  - Consulta y gestión de consentimientos informados registrados.
  - Política de privacidad y tratamiento de datos de salud.
  - Preferencias de retención y privacidad del asistente de voz.
  - Gestión de sesiones activas en navegadores y dispositivos.
  - Solicitud de rectificación y ejercicio de derechos ARCO.

### Pantalla 10. Ayuda y Accesibilidad
- **Objetivo:** Facilitar el uso inclusivo a personas con distintos niveles de experiencia digital.
- **Funciones:**
  - Tutorial interactivo de inicio y consulta de estudios.
  - Guía de estados e iconografía clínica.
  - Guía del asistente de voz y comandos útiles.
  - Preguntas frecuentes (FAQ) y canal de contacto con soporte institucional.
  - Ajustes de accesibilidad en vivo: modo alto contraste, aumento de tipografía, lectura en voz alta y modo sin animaciones.

---

## 5. Asistente MedDetect: Botón Flotante y Avatar Integrados

### 5.1. Comportamiento del Botón y Panel
- Botón flotante siempre visible en la esquina inferior derecha del módulo del paciente.
- Al pulsarlo, despliega un panel de conversación flotante moderno con avatar integrado.
- Controles en el panel: Minimizar, expandir a pantalla completa, cerrar, activar micrófono y limpiar conversación.
- Totalmente interactivo: admite texto escrito y comandos por voz mediante síntesis y reconocimiento.
- No interrumpe ni bloquea la navegación de la plataforma.

### 5.2. Apariencia y Estados del Avatar
- **Diseño:** Azul médico (`#2E4057`), blanco y turquesa (`#0D9488` / `#22D3EE`). Amigable, tecnológico, profesional sin simular ser un médico de carne y hueso.
- **Estados Visuales Sincronizados:**
  - *En reposo:* Halo azul suave, icono receptivo.
  - *Escuchando:* Onda expansiva turquesa animada, indicador visible de micrófono activo.
  - *Procesando:* Giro circular suave y destellos sutiles de IA.
  - *Hablando:* Ecualizador de ondas de voz sutiles durante la locución TTS.
  - *Error:* Borde ambarino de advertencia con sugerencia de alternativa escrita.

### 5.3. Capacidades y Comandos Asistidos
- **Navegación:** "Abre mis estudios", "Llévame a mi perfil", "Quiero ver mis consultas", "Vuelve al inicio".
- **Búsqueda:** "Busca mi último informe publicado", "¿Tengo documentos nuevos?", "Muéstrame los estudios disponibles".
- **Comprensión Médica en Lenguaje Sencillo:** "Explícame qué significa infiltrado basal", "Resume mi informe en palabras sencillas".
- **Registro y Dictado:** "Quiero registrar mis síntomas de hoy", "Anota que tuve tos seca y dificultad leve al subir escaleras".
- **Control de Voz:** "Habla más despacio", "Repite la respuesta", "Detén el micrófono", "Cambia a modo texto".
- **Orientación Segura:** Límites éticos estrictos: si el paciente consulta sobre síntomas graves de alarma (ej. cianosis, dolor torácico opresivo agudo), el asistente orienta de inmediato a acudir al servicio de urgencias.

---

## 6. Flujos Funcionales Completos

### Flujo A. Consulta de un Estudio Autorizado
```mermaid
sequenceDiagram
    autonumber
    actor P as Paciente
    participant UI as Portal Web Paciente
    participant BE as Backend MedDetect
    participant DB as Repositorio Clínico

    P->>UI: Ingresa a "Mis estudios"
    UI->>BE: Solicitar lista de estudios (patient_id)
    BE->>DB: Filtrar solo autorizados y vinculados
    DB-->>BE: Lista de estudios con estado visible
    BE-->>UI: Renderiza tarjetas de estudios
    P->>UI: Selecciona estudio (ej: RX Tórax AP)
    UI->>BE: Verificar autorización de imagen e informe
    BE-->>UI: Entrega imagen médica, informe e IA explicable
    P->>UI: Consulta explicación con Asistente MedDetect
```

### Flujo B. Publicación de un Informe Médico / Laboratorio
```mermaid
sequenceDiagram
    autonumber
    actor L as Laboratorio / Médico
    participant BE as Backend MedDetect
    participant D as Registro Auditoría
    actor P as Paciente

    L->>BE: Registra resultado técnico
    BE->>BE: Validación técnica según tipo
    L->>BE: Médico autoriza publicación formal
    BE->>D: Registrar evento (usuario, fecha, doc_id, motivo)
    BE->>P: Notificación: "Nuevo informe disponible"
    P->>BE: Acceso seguro al informe publicado
```

### Flujo C. Registro de Síntomas por Voz con Borrador
```mermaid
sequenceDiagram
    autonumber
    actor P as Paciente
    participant A as Asistente MedDetect
    participant F as Formulario Mi Evolución
    participant BE as Backend

    P->>A: "Registra que hoy tuve tos moderada y cansancio"
    A->>A: Transcribe audio y extrae campos
    A->>F: Genera borrador estructurado en pantalla
    F->>P: Muestra borrador editable para revisión
    P->>F: Revisa, ajusta intensidad y pulsa "Confirmar y Enviar"
    F->>BE: Almacena en patient_symptom_logs con trazabilidad
```

### Flujo D. Explicación de un Informe en Lenguaje Sencillo
1. El paciente abre un informe médico o de IA publicado.
2. Pulsa el botón flotante del Asistente MedDetect.
3. Solicita: *"Explícame este informe en palabras sencillas"*.
4. El asistente accede exclusivamente al contenido del documento autorizado.
5. Traduce términos técnicos (ej. *infiltrado alveolar*, *atelectasia laminar*) a analogías cotidianas respetando la verdad médica.
6. Incluye aviso de que la explicación no sustituye el consejo facultativo presencial.

---

## 7. Modelo de Datos Lógico del Módulo

| Entidad Lógica | Propósito y Contenido |
| :--- | :--- |
| `patient_profiles` | Perfil del paciente, datos demográficos y vínculo seguro con ficha clínica. |
| `patient_consents` | Consentimientos informados aceptados, versiones y fechas de revocación. |
| `patient_preferences` | Preferencias de accesibilidad, notificaciones y configuración de voz. |
| `patient_symptom_logs` | Registro longitudinal de síntomas, escalas de intensidad (mMRC) y notas. |
| `patient_questionnaires` | Cuestionarios respiratorios estandarizados y respuestas del paciente. |
| `patient_document_links` | Relación de documentos autorizados para consulta con tokens de acceso seguro. |
| `patient_notifications` | Notificaciones internas dirigidas al paciente con enlace directo. |
| `document_publications` | Estado de publicación, usuario autorizante, fecha y motivo de visibilidad. |
| `assistant_conversations` | Sesiones conversacionales temporales del paciente con el asistente. |
| `assistant_messages` | Mensajes intercambiados respetando la política de minimización de datos. |
| `assistant_action_logs` | Registro de acciones ejecutadas por el asistente (navegación, borradores). |
| `audit_logs` | Bitácora inmutable de accesos y consultas a datos de salud. |

---

## 8. Matriz de Requisitos Funcionales (RF-PAC)

- **RF-PAC-01:** Permitir acceso seguro mediante credenciales y recuperación de cuenta verificada.
- **RF-PAC-02:** Gestionar datos personales autorizados y preferencias de contacto.
- **RF-PAC-03:** Mostrar el panel inicial (Dashboard) con resumen veraz y pendientes.
- **RF-PAC-04:** Consultar información clínica personal publicada y autorizada.
- **RF-PAC-05:** Consultar estudios e imágenes médicas autorizadas con visor interactivo.
- **RF-PAC-06:** Consultar informes médicos y de laboratorio publicados.
- **RF-PAC-07:** Registrar síntomas respiratorios mediante escalas validadas.
- **RF-PAC-08:** Permitir crear borradores de evolución, editarlos y confirmarlos antes de enviarlos.
- **RF-PAC-09:** Consultar notificaciones y novedades en el portal.
- **RF-PAC-10:** Integrar el Asistente MedDetect como botón flotante con avatar en todas las pantallas.
- **RF-PAC-11:** Integrar reconocimiento de voz (STT) y síntesis de voz (TTS) con alternativa por texto.
- **RF-PAC-12:** Ejecutar comandos de navegación y apertura de pantallas por voz o texto.
- **RF-PAC-13:** Permitir dictado asistido de síntomas con revisión obligatoria antes del guardado.
- **RF-PAC-14:** Explicar términos médicos en lenguaje claro basándose solo en contenido autorizado.
- **RF-PAC-15:** Gestionar preferencias de privacidad, accesibilidad y voz.
- **RF-PAC-16:** Restringir estrictamente el acceso a cualquier dato ajeno al expediente del paciente.
- **RF-PAC-17:** Registrar auditoría de accesos y eventos de publicación.
- **RF-PAC-18:** Proporcionar estados vacíos amigables y alternativas de alto contraste.
- **RF-PAC-19:** Diferenciar visualmente datos declarados, resultados de laboratorio y resultados de IA.
- **RF-PAC-20:** Permitir solicitar correcciones de datos y soporte institucional.
- **RF-PAC-21:** Controlar la visibilidad de documentos según la matriz de publicación autorizada.
- **RF-PAC-22:** Impedir que el asistente eluda las reglas de autorización del sistema.

---

## 9. Requisitos No Funcionales (RNF)

- **Seguridad:** Autenticación protegida, tokens de sesión y acceso estricto por rol de paciente.
- **Privacidad:** Minimización de datos y política de no retención prolongada de grabaciones de voz.
- **Usabilidad:** Diseño limpio, empático, tipografía de alta legibilidad y jerarquía visual armoniosa.
- **Accesibilidad:** Cumplimiento de directrices WCAG 2.1 AA (contraste, foco por teclado y escalado).
- **Rendimiento:** Tiempos de respuesta menores a 500ms en navegación y carga fluida de imágenes.
- **Disponibilidad:** Si el servicio de voz no está disponible en el navegador, la aplicación opera al 100% por vía escrita.

---

## 10. Criterios de Aceptación Verificables

1. Un paciente no puede ver información ni estudios pertenecientes a otro paciente.
2. Un estudio o informe no publicado permanece invisible en el portal del paciente.
3. Un análisis de IA se muestra como apoyo explicable autorizado, jamás como diagnóstico final automático.
4. El sistema distingue la validación técnica del laboratorio de la autorización médica de publicación.
5. El registro de síntomas por voz pasa por una etapa de borrador y confirmación explícita.
6. El botón flotante abre el panel del asistente con avatar animado según el estado de la voz.
7. La aplicación funciona con fluidez tanto en pantallas de escritorio como en tablets y móviles.
8. La interfaz proporciona una experiencia estética, confiable, accesible y moderna.
