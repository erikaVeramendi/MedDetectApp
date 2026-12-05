# MedDetect Flutter (`clients/meddetect_mobile`)

Aplicación móvil nativa desarrollada en **Flutter** como adaptación integral de la plataforma **MedDetect Web**, reutilizando el mismo backend (`services/core_api`, `services/ai_service`, `services/voice_service`), la misma base de datos PostgreSQL (`meddetect_db`), almacenamiento compartido (`/media/radiographs`, `/media/documents`) y los mismos usuarios, credenciales y roles.

## Características Principales

- **Coexistencia 100 % intacta con MedDetect Web:** `clients/meddetect_web` permanece sin alteración; ambos clientes leen y actualizan la misma fuente de datos.
- **Control Transversal por Voz en Español (`GlobalVoiceController` + `GlobalVoiceOverlay`):**
  - Reconocimiento nativo en español (`speech_to_text`) + respaldo clínico con `Whisper` (`record` -> `:8002/api/v1/voice/transcribe`).
  - Síntesis de voz hablada en español (`flutter_tts`).
  - Comprensión de lenguaje natural e intenciones multi-turno (`:8002/api/v1/voice/command-intent` + motor local `LocalSpanishIntentEngine`).
  - **Seguridad Clínica (`Two-Step Commit`):** Ninguna acción sensible se ejecuta automáticamente; toda escritura muestra una tarjeta de resumen editable y exige confirmación explícita del usuario autenticado.
- **Conexión Flexible Móvil:** Configurador integrado en Login para Emulador Android (`10.0.2.2`), USB/Localhost o teléfono físico por red Wi-Fi (`IP LAN`).

## Ejecución

1. Levantar servicios compartidos desde `scripts/`:
   - `.\scripts\run_core_api.ps1` (Puerto `8000`)
   - `.\scripts\run_ai_service.ps1` (Puerto `8001`)
   - `.\scripts\run_voice_service.ps1` (Puerto `8002`)
2. Ejecutar la aplicación móvil en emulador o teléfono conectado:
   - `.\scripts\run_mobile.ps1` (o `.\scripts\run_mobile.ps1 -HostIp 192.168.1.X` para dispositivo físico en red local).
