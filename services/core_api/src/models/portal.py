import uuid
from datetime import datetime
from sqlalchemy import Column, String, Integer, Boolean, DateTime, Text, ForeignKey
from sqlalchemy.orm import relationship
from ..db.base import Base


class PatientSymptomLog(Base):
    __tablename__ = "patient_symptom_logs"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    patient_id = Column(String(36), ForeignKey("patients.id", ondelete="CASCADE"), nullable=False, index=True)
    logged_at = Column(DateTime, default=datetime.utcnow, nullable=False, index=True)

    dyspnea_mmrc = Column(Integer, default=1, nullable=False)
    intensity_score = Column(Integer, default=3, nullable=False)
    cough_level = Column(String(50), default="Leve", nullable=False)
    fever_present = Column(Boolean, default=False, nullable=False)
    perceived_evolution = Column(String(100), default="Estable", nullable=False)
    notes = Column(Text, nullable=True)
    source = Column(String(50), default="manual", nullable=False)  # 'manual' | 'pulmi_ia'

    patient = relationship("Patient", back_populates="symptom_logs")


class PatientDocument(Base):
    __tablename__ = "patient_documents"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    patient_id = Column(String(36), ForeignKey("patients.id", ondelete="CASCADE"), nullable=False, index=True)
    title = Column(String(255), nullable=False)
    category = Column(String(100), default="Informe Clínico", nullable=False)
    file_format = Column(String(50), default="PDF", nullable=False)
    file_path = Column(String(500), nullable=False)
    size_bytes = Column(Integer, default=0, nullable=False)
    uploaded_at = Column(DateTime, default=datetime.utcnow, nullable=False, index=True)
    uploaded_by = Column(String(200), default="Paciente", nullable=False)

    patient = relationship("Patient", back_populates="documents")
