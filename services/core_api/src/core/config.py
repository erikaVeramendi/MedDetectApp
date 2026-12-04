import os
from typing import List, Optional
from urllib.parse import quote_plus
from pydantic_settings import BaseSettings

# Forzar UTF-8 en libpq antes de cualquier conexión psycopg2 en Windows
os.environ["PGCLIENTENCODING"] = "UTF8"


class Settings(BaseSettings):
    PROJECT_NAME: str = "MedDetect Core API"
    VERSION: str = "1.0.0"
    API_V1_STR: str = "/api/v1"

    # Secret Key for JWT
    SECRET_KEY: str = "meddetect_super_secret_jwt_key_2026_clinical_research"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60 * 24  # 24 horas

    # Parámetros de conexión PostgreSQL
    POSTGRES_USER: str = "postgres"
    POSTGRES_PASSWORD: str = "9382286"
    POSTGRES_HOST: str = "localhost"
    POSTGRES_PORT: int = 5432
    POSTGRES_DB: str = "meddetect_db"

    DATABASE_URL: Optional[str] = None

    @property
    def sqlalchemy_database_uri(self) -> str:
        if self.DATABASE_URL:
            return self.DATABASE_URL
        encoded_pw = quote_plus(self.POSTGRES_PASSWORD)
        return (
            f"postgresql+psycopg2://{self.POSTGRES_USER}:{encoded_pw}"
            f"@{self.POSTGRES_HOST}:{self.POSTGRES_PORT}/{self.POSTGRES_DB}"
        )

    @property
    def postgres_maintenance_uri(self) -> str:
        encoded_pw = quote_plus(self.POSTGRES_PASSWORD)
        return (
            f"postgresql+psycopg2://{self.POSTGRES_USER}:{encoded_pw}"
            f"@{self.POSTGRES_HOST}:{self.POSTGRES_PORT}/postgres"
        )

    # CORS Origins
    BACKEND_CORS_ORIGINS: List[str] = [
        "http://localhost",
        "http://localhost:3000",
        "http://localhost:8080",
        "http://localhost:5000",
        "*",
    ]

    # File Storage
    UPLOAD_FOLDER: str = "./storage/radiographs"

    class Config:
        case_sensitive = True
        env_file = ".env"
        env_file_encoding = "utf-8"
        extra = "ignore"


settings = Settings()
