from typing import Optional
from datetime import datetime
from pydantic import BaseModel


class PatientSymptomLogCreate(BaseModel):
    id: Optional[str] = None
    dyspnea_mmrc: int = 1
    intensity_score: int = 3
    cough_level: str = "Leve"
    fever_present: bool = False
    perceived_evolution: str = "Estable"
    notes: Optional[str] = None
    source: str = "manual"
    logged_at: Optional[datetime] = None


class PatientSymptomLogOut(BaseModel):
    id: str
    patient_id: str
    logged_at: datetime
    dyspnea_mmrc: int
    intensity_score: int
    cough_level: str
    fever_present: bool
    perceived_evolution: str
    notes: Optional[str] = None
    source: str

    class Config:
        from_attributes = True


class PatientDocumentOut(BaseModel):
    id: str
    patient_id: str
    title: str
    category: str
    file_format: str
    file_path: str
    size_bytes: int
    uploaded_at: datetime
    uploaded_by: str

    class Config:
        from_attributes = True


class PatientPortalProfileUpdate(BaseModel):
    phone: Optional[str] = None
    email: Optional[str] = None
    address: Optional[str] = None
    allergy_notes: Optional[str] = None
    occupational_exposure: Optional[str] = None
