import uuid
from datetime import datetime
from sqlalchemy import Column, String, DateTime, Text, Float, Boolean, ForeignKey
from sqlalchemy.orm import relationship
from ..db.base import Base

class ImageStudy(Base):
    __tablename__ = "image_studies"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    patient_id = Column(String(36), ForeignKey("patients.id"), nullable=False)
    consultation_id = Column(String(36), ForeignKey("consultations.id"), nullable=True)

    file_name = Column(String(255), nullable=False)
    file_path = Column(String(500), nullable=False)
    sha256_hash = Column(String(64), nullable=False, index=True)
    projection = Column(String(50), default="PA") # "PA", "AP", "Lateral"

    # Resultados de Inferencia IA
    ai_status = Column(String(50), default="pending") # "pending", "processed", "failed"
    primary_suspected_pathology = Column(String(100), nullable=True)
    ai_confidence = Column(Float, nullable=True)
    gradcam_heatmap_path = Column(String(500), nullable=True)
    ai_findings_json = Column(Text, nullable=True)

    # Convalidación Médica Obligatoria
    doctor_validation_status = Column(String(50), default="pending") # "pending", "validated", "refuted"
    doctor_convalidation_notes = Column(Text, nullable=True)
    validated_by_doctor_id = Column(String(36), ForeignKey("users.id"), nullable=True)
    validated_at = Column(DateTime, nullable=True)

    created_at = Column(DateTime, default=datetime.utcnow)

    # Relationships
    patient = relationship("Patient", back_populates="studies")
    consultation = relationship("Consultation", back_populates="studies")
