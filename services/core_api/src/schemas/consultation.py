from typing import Optional
from datetime import datetime
from pydantic import BaseModel

class ConsultationBase(BaseModel):
    patient_id: str
    patient_name: Optional[str] = None
    doctor_id: Optional[str] = None
    doctor_name: Optional[str] = None
    status: str = "draft"
    chief_complaint: str
    respiratory_symptoms: Optional[str] = None
    clinical_history_notes: Optional[str] = None
    temperature: Optional[float] = None
    oxygen_saturation: Optional[float] = None
    heart_rate: Optional[float] = None
    respiratory_rate: Optional[float] = None
    physical_exam: Optional[str] = None
    requires_xray: bool = False
    study_id: Optional[str] = None
    clinical_impression: Optional[str] = None
    treatment_plan: Optional[str] = None
    is_confirmed_by_doctor: bool = False
    finalized_at: Optional[datetime] = None

class ConsultationCreate(ConsultationBase):
    id: Optional[str] = None

class ConsultationOut(ConsultationBase):
    id: str
    created_at: datetime

    class Config:
        from_attributes = True
