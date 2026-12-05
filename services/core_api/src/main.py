import logging
import os
import re
from contextlib import asynccontextmanager
from fastapi import Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from sqlalchemy import text
from sqlalchemy.orm import Session

from .core.config import settings
from .api.v1.api import api_router
from .db.session import engine, SessionLocal, ensure_database_exists, active_database_url, get_db
from .db.base import Base
from .db.init_db import seed_initial_data, ensure_seed_radiograph_files

# Importar todos los modelos para que SQLAlchemy los registre en Base.metadata
from .models.user import User
from .models.patient import Patient
from .models.consultation import Consultation
from .models.study import ImageStudy
from .models.lab_order import LabOrder, LabIncident
from .models.audit import AuditLog
from .models.portal import PatientSymptomLog, PatientDocument
from .models.appointment import Appointment
from .models.notification import AppNotification

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("meddetect.main")

# Garantizar que los directorios de medios existan antes de montar StaticFiles
os.makedirs("./storage/radiographs", exist_ok=True)
os.makedirs("./storage/documents", exist_ok=True)


def _mask_database_url(url: str) -> str:
    return re.sub(r"://([^:]+):([^@]+)@", r"://\1:****@", url)


def _apply_safe_migrations() -> None:
    try:
        with engine.begin() as conn:
            if active_database_url.startswith("postgresql"):
                conn.execute(
                    text("ALTER TABLE image_studies ADD COLUMN IF NOT EXISTS ai_findings_json TEXT")
                )
            else:
                try:
                    conn.execute(text("ALTER TABLE image_studies ADD COLUMN ai_findings_json TEXT"))
                except Exception:
                    pass
    except Exception as mig_exc:
        logger.warning(f"Aviso en migración incremental de columnas: {mig_exc}")


@asynccontextmanager
async def lifespan(app: FastAPI):
    """
    Al iniciar la aplicación:
    1. Asegura directorios ./storage/radiographs y ./storage/documents y archivos PNG semilla.
    2. Asegura que la base de datos 'meddetect_db' exista en PostgreSQL (creándola si no existe).
    3. Crea todas las tablas automáticamente con SQLAlchemy Base.metadata.create_all y aplica migraciones seguras.
    4. Inserta los datos iniciales únicamente si la base de datos es nueva.
    """
    try:
        os.makedirs("./storage/radiographs", exist_ok=True)
        os.makedirs("./storage/documents", exist_ok=True)
        ensure_seed_radiograph_files()
        ensure_database_exists()
        Base.metadata.create_all(bind=engine)
        _apply_safe_migrations()
        logger.info("Tablas de PostgreSQL verificadas / creadas automáticamente.")
        db = SessionLocal()
        try:
            seed_initial_data(db)
        finally:
            db.close()
    except Exception as exc:
        logger.error(
            f"Error al inicializar PostgreSQL ({settings.POSTGRES_HOST}:{settings.POSTGRES_PORT}/{settings.POSTGRES_DB}). "
            f"Verifica tu contraseña en services/core_api/.env. Detalle: {exc}"
        )
    yield


app = FastAPI(
    title=settings.PROJECT_NAME,
    version=settings.VERSION,
    description="Backend Central de MedDetect — Plataforma Web de Asistencia y Triage Clínico (PostgreSQL)",
    openapi_url=f"{settings.API_V1_STR}/openapi.json",
    docs_url=f"{settings.API_V1_STR}/docs",
    redoc_url=f"{settings.API_V1_STR}/redoc",
    lifespan=lifespan,
)

# Configuración de CORS para Flutter Web
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.BACKEND_CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Montar directorio estático para radiografías, mapas Grad-CAM y documentos clínicos
app.mount("/media", StaticFiles(directory="storage"), name="media")

app.include_router(api_router, prefix=settings.API_V1_STR)


@app.get("/health", tags=["Health Check"])
def health_check(db: Session = Depends(get_db)):
    masked_url = _mask_database_url(active_database_url)
    row_counts = {
        "users": db.query(User).count(),
        "patients": db.query(Patient).count(),
        "consultations": db.query(Consultation).count(),
        "image_studies": db.query(ImageStudy).count(),
        "lab_orders": db.query(LabOrder).count(),
        "lab_incidents": db.query(LabIncident).count(),
        "patient_symptom_logs": db.query(PatientSymptomLog).count(),
        "patient_documents": db.query(PatientDocument).count(),
        "appointments": db.query(Appointment).count(),
        "notifications": db.query(AppNotification).count(),
        "audit_logs": db.query(AuditLog).count(),
    }
    return {
        "status": "online",
        "service": "MedDetect Core API",
        "database": masked_url,
        "active_database_url": masked_url,
        "row_counts": row_counts,
        "version": settings.VERSION,
    }


if __name__ == "__main__":
    import uvicorn

    uvicorn.run("src.main:app", host="0.0.0.0", port=8000, reload=True)
