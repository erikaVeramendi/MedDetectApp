import uuid
from datetime import datetime
from sqlalchemy import Column, String, DateTime, Text, Boolean
from ..db.base import Base

class LabOrder(Base):
    __tablename__ = "lab_orders"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    request_code = Column(String(50), unique=True, index=True, nullable=False)
    patient_id = Column(String(36), index=True, nullable=False)
    patient_name = Column(String(200), nullable=False)
    patient_clinical_id = Column(String(50), nullable=False)

    study_name = Column(String(255), nullable=False)
    test_category = Column(String(100), nullable=False)
    requesting_doctor = Column(String(200), nullable=False)
    source = Column(String(100), default="MedDetect Interno")
    external_lab_name = Column(String(200), nullable=True)

    request_date = Column(DateTime, default=datetime.utcnow)
    sample_date = Column(DateTime, nullable=True)
    processed_date = Column(DateTime, nullable=True)

    priority = Column(String(30), default="normal")  # "normal", "urgente"
    status = Column(String(50), default="recibido")  # "recibido", "aceptado", "enProceso", "pendienteValidacion", "validado", "observado"
    clinical_indications = Column(Text, nullable=True)

    # JSON serializados para flexibilidad y trazabilidad
    parameters_json = Column(Text, default="[]")
    documents_json = Column(Text, default="[]")
    checklist_json = Column(Text, default="{}")
    versions_json = Column(Text, default="[]")
    status_timeline_json = Column(Text, default="[]")

    validated_by = Column(String(200), nullable=True)
    validated_at = Column(DateTime, nullable=True)
    registered_by = Column(String(200), nullable=True)

    has_incident = Column(Boolean, default=False)
    incident_summary = Column(Text, nullable=True)

    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)


class LabIncident(Base):
    __tablename__ = "lab_incidents"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    study_code = Column(String(50), index=True, nullable=False)
    title = Column(String(255), nullable=False)
    description = Column(Text, nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow)
    created_by = Column(String(200), nullable=False)
    assigned_to = Column(String(200), nullable=False)
    status = Column(String(50), default="Abierta")  # "Abierta", "En revisión", "Resuelta", "Cerrada"
    resolution_notes = Column(Text, nullable=True)
    resolved_at = Column(DateTime, nullable=True)

