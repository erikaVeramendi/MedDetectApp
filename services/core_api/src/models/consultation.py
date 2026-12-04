import uuid
from datetime import datetime
from sqlalchemy import Column, String, DateTime, Text, Float, Boolean, ForeignKey
from sqlalchemy.orm import relationship
from ..db.base import Base

class Consultation(Base):
    __tablename__ = "consultations"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    patient_id = Column(String(36), ForeignKey("patients.id"), nullable=False)
    patient_name = Column(String(200), nullable=True)
    doctor_id = Column(String(36), ForeignKey("users.id"), nullable=True)
    doctor_name = Column(String(200), nullable=True)

    status = Column(String(50), default="draft")  # "draft", "in_progress", "pending_review", "finalized"
    chief_complaint = Column(Text, nullable=False)
    respiratory_symptoms = Column(Text, nullable=True)  # JSON serializado de síntomas
    clinical_history_notes = Column(Text, nullable=True)

    # Signos Vitales
    temperature = Column(Float, nullable=True)
    oxygen_saturation = Column(Float, nullable=True)
    heart_rate = Column(Float, nullable=True)
    respiratory_rate = Column(Float, nullable=True)

    physical_exam = Column(Text, nullable=True)
    requires_xray = Column(Boolean, default=False)
    study_id = Column(String(50), nullable=True)
    clinical_impression = Column(Text, nullable=True)
    treatment_plan = Column(Text, nullable=True)
    is_confirmed_by_doctor = Column(Boolean, default=False)
    finalized_at = Column(DateTime, nullable=True)

    created_at = Column(DateTime, default=datetime.utcnow)

    # Relationships
    patient = relationship("Patient", back_populates="consultations")
    studies = relationship("ImageStudy", back_populates="consultation")
