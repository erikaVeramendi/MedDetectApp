from typing import Optional
from datetime import date, datetime
from pydantic import BaseModel

class PatientBase(BaseModel):
    medical_record_number: str
    national_id: str
    first_name: str
    last_name: str
    birth_date: date
    gender: str
    phone: Optional[str] = None
    email: Optional[str] = None
    address: Optional[str] = None

    # Factores de riesgo respiratorio
    has_smoking_history: bool = False
    has_copd: bool = False
    has_asthma: bool = False
    has_hypertension: bool = False
    has_diabetes: bool = False
    occupational_exposure: Optional[str] = None
    allergy_notes: Optional[str] = None
    status: str = "active"
    last_consultation_date: Optional[datetime] = None
    last_clinical_activity: Optional[str] = None
    tracking_status: str = "En seguimiento activo"

class PatientCreate(PatientBase):
    id: Optional[str] = None

class PatientUpdate(BaseModel):
    medical_record_number: Optional[str] = None
    national_id: Optional[str] = None
    first_name: Optional[str] = None
    last_name: Optional[str] = None
    birth_date: Optional[date] = None
    gender: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[str] = None
    address: Optional[str] = None
    has_smoking_history: Optional[bool] = None
    has_copd: Optional[bool] = None
    has_asthma: Optional[bool] = None
    has_hypertension: Optional[bool] = None
    has_diabetes: Optional[bool] = None
    occupational_exposure: Optional[str] = None
    allergy_notes: Optional[str] = None
    status: Optional[str] = None
    last_consultation_date: Optional[datetime] = None
    last_clinical_activity: Optional[str] = None
    tracking_status: Optional[str] = None

class PatientOut(PatientBase):
    id: str
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True
