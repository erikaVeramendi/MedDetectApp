import uuid
from datetime import datetime
from sqlalchemy import Column, String, Boolean, DateTime, Date, Text
from sqlalchemy.orm import relationship
from ..db.base import Base

class Patient(Base):
    __tablename__ = "patients"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    medical_record_number = Column(String(50), unique=True, index=True, nullable=False)
    national_id = Column(String(50), unique=True, index=True, nullable=False)  # RUT o DNI
    first_name = Column(String(100), nullable=False)
    last_name = Column(String(100), nullable=False)
    birth_date = Column(Date, nullable=False)
    gender = Column(String(20), nullable=False)
    phone = Column(String(50), nullable=True)
    email = Column(String(100), nullable=True)
    address = Column(String(255), nullable=True)

    # Factores de Riesgo Respiratorio
    has_smoking_history = Column(Boolean, default=False)
    has_copd = Column(Boolean, default=False)
    has_asthma = Column(Boolean, default=False)
    has_hypertension = Column(Boolean, default=False)
    has_diabetes = Column(Boolean, default=False)
    occupational_exposure = Column(String(255), nullable=True)
    allergy_notes = Column(Text, nullable=True)

    status = Column(String(50), default="active")  # "active", "in_treatment", "discharged"
    last_consultation_date = Column(DateTime, nullable=True)
    last_clinical_activity = Column(String(255), nullable=True)
    tracking_status = Column(String(100), default="En seguimiento activo")

    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    # Relationships
    consultations = relationship("Consultation", back_populates="patient", cascade="all, delete-orphan")
    studies = relationship("ImageStudy", back_populates="patient", cascade="all, delete-orphan")
    symptom_logs = relationship("PatientSymptomLog", back_populates="patient", cascade="all, delete-orphan")
    documents = relationship("PatientDocument", back_populates="patient", cascade="all, delete-orphan")
