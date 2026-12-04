"""
Script de inicialización y verificación directa de PostgreSQL para MedDetect.
1. Crea la base de datos 'meddetect_db' automáticamente si no existe.
2. Crea todas las tablas del modelo relacional con SQLAlchemy (sin borrar datos existentes).
3. Carga las cuentas semilla (4 roles), pacientes, consultas, estudios, órdenes de laboratorio y portal.
"""
import os
import sys

# Asegurar que el directorio raíz de core_api esté en sys.path y sea el cwd para leer .env
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
os.chdir(BASE_DIR)
if BASE_DIR not in sys.path:
    sys.path.insert(0, BASE_DIR)

from sqlalchemy import inspect, text

from src.core.config import settings
from src.db.session import engine, SessionLocal, active_database_url
from src.db.base import Base
from src.db.init_db import seed_initial_data

from src.models.user import User
from src.models.patient import Patient
from src.models.consultation import Consultation
from src.models.study import ImageStudy
from src.models.lab_order import LabOrder, LabIncident
from src.models.audit import AuditLog
from src.models.portal import PatientSymptomLog, PatientDocument


def _ensure_schema_columns() -> None:
    with engine.begin() as conn:
        if active_database_url.startswith("postgresql"):
            conn.execute(text("ALTER TABLE image_studies ADD COLUMN IF NOT EXISTS ai_findings_json TEXT"))
        else:
            try:
                conn.execute(text("ALTER TABLE image_studies ADD COLUMN ai_findings_json TEXT"))
            except Exception:
                pass


def main() -> int:
    if active_database_url.startswith("postgresql"):
        print(f"Conexión activa a PostgreSQL: {settings.POSTGRES_HOST}:{settings.POSTGRES_PORT}/{settings.POSTGRES_DB}")
    else:
        print(
            f"AVISO: PostgreSQL en {settings.POSTGRES_HOST}:{settings.POSTGRES_PORT} rechazó la contraseña "
            f"para el usuario '{settings.POSTGRES_USER}'. Usando BD local de respaldo hasta que confirmes la clave en .env."
        )

    Base.metadata.create_all(bind=engine)
    _ensure_schema_columns()

    inspector = inspect(engine)
    tables = inspector.get_table_names()
    print(f"Tablas creadas y activas ({len(tables)}): {', '.join(tables)}")

    db = SessionLocal()
    try:
        seed_initial_data(db)
        u_count = db.query(User).count()
        p_count = db.query(Patient).count()
        c_count = db.query(Consultation).count()
        s_count = db.query(ImageStudy).count()
        l_count = db.query(LabOrder).count()
        sym_count = db.query(PatientSymptomLog).count()
        doc_count = db.query(PatientDocument).count()
        print(
            f"Registros cargados -> Usuarios: {u_count} | Pacientes: {p_count} | "
            f"Consultas: {c_count} | Estudios RX: {s_count} | Órdenes Lab: {l_count} | "
            f"Bitácora Síntomas: {sym_count} | Documentos Portal: {doc_count}"
        )
    finally:
        db.close()

    return 0


if __name__ == "__main__":
    sys.exit(main())
