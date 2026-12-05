import uuid
from datetime import datetime
from sqlalchemy import Column, String, DateTime, Text, ForeignKey
from sqlalchemy.orm import relationship
from ..db.base import Base


class Appointment(Base):
    __tablename__ = "appointments"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    patient_id = Column(String(36), ForeignKey("patients.id", ondelete="CASCADE"), nullable=False, index=True)
    patient_name = Column(String(200), nullable=False)
    doctor_id = Column(String(36), ForeignKey("users.id"), nullable=True, index=True)
    doctor_name = Column(String(200), default="Dra. Camila Valenzuela", nullable=False)
    specialty = Column(String(150), default="Neumología y Patologías Respiratorias", nullable=False)
    institution = Column(String(255), default="Hospital Clínico Central • Policlínico de Tórax", nullable=False)
    scheduled_at = Column(DateTime, nullable=False, index=True)
    reason = Column(Text, nullable=False)
    modality = Column(String(60), default="Presencial", nullable=False)  # Presencial | Control Telemedicina
    status = Column(String(50), default="confirmed", nullable=False)  # requested | confirmed | rescheduled | cancelled | completed
    notes = Column(Text, nullable=True)
    created_by_role = Column(String(50), default="patient", nullable=False)
    channel = Column(String(50), default="web_or_mobile", nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)

    patient = relationship("Patient")
