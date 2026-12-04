from typing import Optional, List, Dict, Any
from datetime import datetime
from pydantic import BaseModel

class LabOrderBase(BaseModel):
    request_code: str
    patient_id: str
    patient_name: str
    patient_clinical_id: str
    study_name: str
    test_category: str
    requesting_doctor: str
    source: str = "MedDetect Interno"
    external_lab_name: Optional[str] = None
    request_date: Optional[datetime] = None
    sample_date: Optional[datetime] = None
    processed_date: Optional[datetime] = None
    priority: str = "normal"
    status: str = "recibido"
    clinical_indications: Optional[str] = None
    parameters: List[Dict[str, Any]] = []
    documents: List[Dict[str, Any]] = []
    checklist: Dict[str, Any] = {}
    versions: List[Dict[str, Any]] = []
    status_timeline: List[str] = []
    validated_by: Optional[str] = None
    validated_at: Optional[datetime] = None
    registered_by: Optional[str] = None
    has_incident: bool = False
    incident_summary: Optional[str] = None

class LabOrderCreate(LabOrderBase):
    id: Optional[str] = None

class LabOrderUpdate(BaseModel):
    status: Optional[str] = None
    sample_date: Optional[datetime] = None
    processed_date: Optional[datetime] = None
    parameters: Optional[List[Dict[str, Any]]] = None
    documents: Optional[List[Dict[str, Any]]] = None
    checklist: Optional[Dict[str, Any]] = None
    versions: Optional[List[Dict[str, Any]]] = None
    status_timeline: Optional[List[str]] = None
    validated_by: Optional[str] = None
    validated_at: Optional[datetime] = None
    registered_by: Optional[str] = None
    has_incident: Optional[bool] = None
    incident_summary: Optional[str] = None

class LabOrderOut(LabOrderBase):
    id: str
    created_at: datetime
    updated_at: datetime

class LabIncidentCreate(BaseModel):
    id: Optional[str] = None
    study_code: str
    title: str
    description: str
    created_by: str
    assigned_to: str
    status: str = "Abierta"

class LabIncidentResolve(BaseModel):
    status: str = "Resuelta"
    resolution_notes: str

class LabIncidentOut(BaseModel):
    id: str
    study_code: str
    title: str
    description: str
    created_at: datetime
    created_by: str
    assigned_to: str
    status: str
    resolution_notes: Optional[str] = None
    resolved_at: Optional[datetime] = None

    class Config:
        from_attributes = True

