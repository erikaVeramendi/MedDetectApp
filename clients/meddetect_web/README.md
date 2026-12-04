# MedDetect Web — Plataforma Clínica Asistida por Inteligencia Artificial

> **Naturaleza del Proyecto:** Prototipo de investigación y apoyo a la toma de decisiones clínicas en patologías respiratorias. **No** es un dispositivo médico autónomo ni reemplaza el criterio del profesional de salud facultativo.

---

## 🏛️ Arquitectura de Carpetas (Feature-Driven Clean Architecture)

El código fuente en `lib/` está organizado bajo una arquitectura modular por características (*Feature-First Clean Architecture*), garantizando alta cohesión, desacoplamiento estricto y facilidad de mantenimiento:

```
lib/
├── app/                                 # Configuración global de la aplicación
│   ├── app.dart                         # MaterialApp.router con inyección de estado y temas
│   ├── router/
│   │   ├── app_router.dart              # GoRouter con guardas de autenticación y RBAC
│   │   └── route_names.dart             # Nombres y paths constantes de rutas
│   └── theme/
│       ├── app_colors.dart              # Paleta médica clínica (Teal, Navy Slate, Cyan, Alertas)
│       ├── app_theme.dart               # Temas Light y Dark con Material 3 moderno
│       └── app_typography.dart          # Jerarquía tipográfica clínica
│
├── core/                                # Componentes compartidos y transversales
│   ├── constants/
│   │   ├── api_endpoints.dart           # Endpoints hacia FastAPI, AI Service y Voice Service
│   │   └── app_constants.dart           # Constantes del sistema y disclaimer médico
│   ├── network/
│   │   ├── api_client.dart              # Cliente HTTP centralizado con inyección JWT
│   │   └── http_exceptions.dart         # Excepciones tipadas (Unauthorized, Forbidden, ServerError)
│   ├── utils/
│   │   ├── date_utils.dart              # Formateador de fechas clínicas y cálculo de edad
│   │   └── validators.dart              # Validadores de formularios médicos (RUT/DNI, Email)
│   └── widgets/
│       ├── app_scaffold.dart            # Layout maestro con TopBar médica y atajos
│       ├── clinical_badge.dart          # Badges de triage (Urgente, Control, Validado, Normal)
│       ├── metric_card.dart             # Tarjeta KPI con iconos e indicadores de salud
│       ├── empty_state_view.dart        # Vista de estado vacío consistente
│       └── sidebar_navigation.dart      # Barra lateral reactiva con filtrado por rol RBAC
│
└── features/                            # Módulos funcionales desacoplados
    ├── auth/                            # 1. Autenticación & Control de Acceso por Roles (RBAC)
    │   ├── data/auth_repository.dart    # Repositorio de sesión y perfiles demo rápidos
    │   ├── domain/user_model.dart       # Modelo de usuario con permisos de rol
    │   ├── domain/auth_state.dart       # Estado reactivo de sesión
    │   └── presentation/login_screen.dart # Pantalla de acceso con selector de roles
    │
    ├── dashboard/                       # 2. Panel Clínico Operativo
    │   ├── domain/dashboard_summary_model.dart # KPIs, alertas y estudios pendientes
    │   └── presentation/clinical_dashboard_screen.dart # Vista operativa médica
    │
    ├── patients/                        # 3 & 4. Gestión de Pacientes y Ficha 360°
    │   ├── data/patient_repository.dart # Repositorio de pacientes y antecedentes
    │   ├── domain/patient_model.dart    # Modelo integral y factores de riesgo respiratorio
    │   └── presentation/
    │       ├── patient_list_screen.dart # Buscador reactivo y tabla de pacientes
    │       ├── patient_detail_screen.dart # Ficha Integral 360° (Pestañas clínicas)
    │       └── register_patient_screen.dart # Formulario de alta rápida
    │
    ├── consultation/                    # 5. Consulta Médica Estructurada
    │   ├── domain/consultation_model.dart # Semiología, signos vitales y plan
    │   └── presentation/new_consultation_screen.dart # Wizard por pasos (Motivo, Síntomas, Examen, RX)
    │
    ├── medical_images/                  # 6. Módulo de Imágenes Radiológicas
    │   ├── domain/medical_study_model.dart # Metadatos e integridad SHA-256
    │   └── presentation/image_upload_screen.dart # Carga drag-and-drop y proyección
    │
    ├── ai_analysis/                     # 7 & 8. Inferencia IA, Grad-CAM & Convalidación
    │   ├── domain/ai_analysis_model.dart # Probabilidades por patología y métricas
    │   └── presentation/
    │       ├── ai_analysis_screen.dart  # Pantalla principal con dictamen médico obligatorio
    │       └── widgets/grad_cam_viewer.dart # Visor radiológico con slider Grad-CAM
    │
    ├── longitudinal_tracking/           # 9 & 10. Seguimiento Longitudinal & Split-View
    │   ├── domain/tracking_model.dart   # Hitos cronológicos de evolución
    │   └── presentation/split_comparison_screen.dart # Comparador Basal vs Control
    │
    ├── voice_dictation/                 # 11 & 12. Dictado Clínico (Whisper + Ollama)
    │   ├── domain/voice_models.dart     # Transcripción y entidades extraídas
    │   └── presentation/voice_dictation_dialog.dart # Modal con simulación NLP
    │
    └── institutional/                   # 14, 15 & 17. Gestión Directiva y Auditoría
        ├── domain/institutional_model.dart # Métricas agregadas y bitácora de auditoría
        └── presentation/
            ├── admin_dashboard_screen.dart # KPIs agregados y privacidad garantizada
            ├── audit_log_screen.dart    # Registro inmutable de trazabilidad médica
            └── user_management_screen.dart # Altas, bajas y asignación de roles
```

---

## 🚀 Cómo Ejecutar Localmente

### Modo Desarrollo Web (Hot Reload):
```bash
flutter run -d chrome
```

### Compilar para Producción:
```bash
flutter build web
```

---

## 🔒 Matriz de Roles (RBAC)

- **Médico Facultativo (`doctor`):** Acceso total al flujo clínico (Dashboard médico, Ficha 360°, Consulta, Radiografías, Análisis IA con Grad-CAM, Seguimiento y Dictado por voz).
- **Administrador Institucional (`admin`):** Acceso a métricas macro agregadas y anonimizadas, Bitácora de Auditoría inmutable y Gestión de Usuarios/Roles.
