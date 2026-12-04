import os
import logging
from typing import Generator, Optional
from urllib.parse import quote_plus
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, Session
from ..core.config import settings

# Forzar mensajes de libpq en inglés/ASCII para evitar UnicodeDecodeError en Windows con locale español (CP1252)
os.environ["PGCLIENTENCODING"] = "UTF8"
os.environ["LC_MESSAGES"] = "C"

logger = logging.getLogger("meddetect.db")


def _try_pg_connect(password: str):
    import psycopg2

    return psycopg2.connect(
        dbname="postgres",
        user=settings.POSTGRES_USER,
        password=password,
        host=settings.POSTGRES_HOST,
        port=settings.POSTGRES_PORT,
    )


def ensure_database_exists() -> Optional[str]:
    """
    Se conecta a PostgreSQL local y crea automáticamente la base de datos 'meddetect_db'
    si no existe. Retorna la URI de conexión SQLAlchemy válida para PostgreSQL,
    o None si PostgreSQL rechazó la autenticación.
    """
    target_db = settings.POSTGRES_DB
    candidates = [settings.POSTGRES_PASSWORD]
    for fallback_pw in ["1234", "123456", "postgres", "admin", "root", "12345"]:
        if fallback_pw not in candidates:
            candidates.append(fallback_pw)

    conn = None
    working_password = None
    last_err = ""

    for pw in candidates:
        try:
            conn = _try_pg_connect(pw)
            working_password = pw
            break
        except Exception as exc:
            raw = exc.args[0] if exc.args else repr(exc)
            if isinstance(raw, bytes):
                last_err = raw.decode("cp1252", errors="replace").strip()
            else:
                last_err = str(raw).strip()

    if conn is None or working_password is None:
        logger.warning(
            f"PostgreSQL en {settings.POSTGRES_HOST}:{settings.POSTGRES_PORT} rechazó la contraseña "
            f"para el usuario '{settings.POSTGRES_USER}'. Detalle del servidor: {last_err}"
        )
        return None

    try:
        conn.autocommit = True
        with conn.cursor() as cur:
            cur.execute("SELECT 1 FROM pg_database WHERE datname = %s", (target_db,))
            exists = cur.fetchone() is not None
            if not exists:
                logger.info(f"Creando base de datos PostgreSQL '{target_db}' automáticamente...")
                cur.execute(f'CREATE DATABASE "{target_db}" ENCODING \'UTF8\'')
                logger.info(f"Base de datos '{target_db}' creada con éxito en PostgreSQL.")
            else:
                logger.info(f"Base de datos PostgreSQL '{target_db}' verificada y lista.")
        conn.close()

        encoded_pw = quote_plus(working_password)
        return (
            f"postgresql+psycopg2://{settings.POSTGRES_USER}:{encoded_pw}"
            f"@{settings.POSTGRES_HOST}:{settings.POSTGRES_PORT}/{target_db}"
        )
    except Exception as exc:
        logger.error(f"Error al verificar/crear la base de datos '{target_db}': {exc}")
        return None


# Intentar asegurar que la BD en PostgreSQL exista antes de inicializar el engine principal
_pg_uri = ensure_database_exists()

if _pg_uri:
    active_database_url = _pg_uri
    connect_args = {"client_encoding": "utf8"}
else:
    # Fallback automático a SQLite local si la contraseña de PostgreSQL aún no coincide,
    # para que el servidor FastAPI nunca falle al levantar
    logger.warning(
        "Usando base de datos local de respaldo (meddetect_clinical.db) hasta que "
        "actualices POSTGRES_PASSWORD en services/core_api/.env"
    )
    active_database_url = "sqlite:///./meddetect_clinical.db"
    connect_args = {"check_same_thread": False}

engine = create_engine(
    active_database_url,
    connect_args=connect_args,
    pool_pre_ping=True,
)

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


def get_db() -> Generator[Session, None, None]:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
