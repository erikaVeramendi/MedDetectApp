from datetime import datetime
from typing import Optional
from pydantic import BaseModel


class AppointmentCreate(BaseModel):
    id: Optional[str] = None
    patient_id: Optional[str] = None
    patient_name: Optional[str] = None
    doctor_id: Optional[str] = None
    doctor_name: Optional[str] = "Dra. Camila Valenzuela"
    specialty: Optional[str] = "Neumología y Patologías Respiratorias"
    institution: Optional[str] = "Hospital Clínico Central • Policlínico de Tórax"
    scheduled_at: datetime
    reason: str
    modality: Optional[str] = "Presencial"
    status: Optional[str] = None
    notes: Optional[str] = None
    channel: Optional[str] = "mobile"


class AppointmentUpdate(BaseModel):
    scheduled_at: Optional[datetime] = None
    reason: Optional[str] = None
    modality: Optional[str] = None
    status: Optional[str] = None
    notes: Optional[str] = None
    channel: Optional[str] = "mobile"


class AppointmentOut(BaseModel):
    id: str
    patient_id: str
    patient_name: str
    doctor_id: Optional[str] = None
    doctor_name: str
    specialty: str
    institution: str
    scheduled_at: datetime
    reason: str
    modality: str
    status: str
    notes: Optional[str] = None
    created_by_role: str
    channel: str
    created_at: datetime
    updated_at: Optional[datetime] = None

    class Config:
        from_attributes = True
