from typing import Optional
from datetime import datetime
from pydantic import BaseModel


class ImageStudyBase(BaseModel):
    patient_id: str
    consultation_id: Optional[str] = None
    projection: str = "PA"


class ImageStudyValidation(BaseModel):
    doctor_validation_status: str  # "validated", "refuted"
    doctor_convalidation_notes: str


class ImageStudyOut(ImageStudyBase):
    id: str
    patient_name: Optional[str] = None
    file_name: str
    file_path: Optional[str] = None
    sha256_hash: str
    ai_status: str
    primary_suspected_pathology: Optional[str] = None
    ai_confidence: Optional[float] = None
    gradcam_heatmap_path: Optional[str] = None
    ai_findings_json: Optional[str] = None
    doctor_validation_status: str
    doctor_convalidation_notes: Optional[str] = None
    validated_by_doctor_id: Optional[str] = None
    validated_at: Optional[datetime] = None
    created_at: datetime

    class Config:
        from_attributes = True
