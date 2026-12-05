from typing import List, Optional
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from ....db.session import get_db
from ....models.consultation import Consultation
from ....models.patient import Patient
from ....models.user import User
from ....models.audit import AuditLog
from ....schemas.consultation import ConsultationCreate, ConsultationOut
from .auth import get_current_user, resolve_linked_patient_id

router = APIRouter()


@router.get("", response_model=List[ConsultationOut])
def get_consultations(
    patient_id: Optional[str] = Query(None),
    status: Optional[str] = Query(None),
    query: Optional[str] = Query(None),
    skip: int = 0,
    limit: int = 50,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    q = db.query(Consultation)
    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        if not own_pid:
            return []
        q = q.filter(Consultation.patient_id == own_pid)
    elif patient_id:
        q = q.filter(Consultation.patient_id == patient_id)
    if status:
        q = q.filter(Consultation.status == status)
    if query:
        pattern = f"%{query}%"
        q = q.filter(
            (Consultation.patient_name.ilike(pattern))
            | (Consultation.chief_complaint.ilike(pattern))
            | (Consultation.clinical_impression.ilike(pattern))
        )
    return q.order_by(Consultation.created_at.desc()).offset(skip).limit(limit).all()


@router.get("/{consultation_id}", response_model=ConsultationOut)
def get_consultation_by_id(
    consultation_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    cons = db.query(Consultation).filter(Consultation.id == consultation_id).first()
    if not cons:
        raise HTTPException(status_code=404, detail="Consulta médica no encontrada.")
    return cons


@router.post("", response_model=ConsultationOut)
def create_or_save_consultation(
    cons_in: ConsultationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        if own_pid and cons_in.patient_id != own_pid:
            raise HTTPException(status_code=403, detail="No autorizado para registrar consultas en otro expediente.")
    patient = db.query(Patient).filter(Patient.id == cons_in.patient_id).first()

    # Si ya existe una consulta con ese ID, actualizarla (permite guardar borradores y finalizar)
    existing = None
    if cons_in.id:
        existing = db.query(Consultation).filter(Consultation.id == cons_in.id).first()

    data = cons_in.model_dump(exclude_none=True)
    if existing:
        for k, v in data.items():
            setattr(existing, k, v)
        consultation = existing
    else:
        consultation = Consultation(**data)
        if not consultation.doctor_id:
            consultation.doctor_id = current_user.id
        if not consultation.doctor_name:
            consultation.doctor_name = current_user.full_name
        if patient and not consultation.patient_name:
            consultation.patient_name = f"{patient.first_name} {patient.last_name}"
        db.add(consultation)

    if patient:
        patient.last_consultation_date = datetime.utcnow()
        patient.last_clinical_activity = f"Consulta ({consultation.status}): {consultation.chief_complaint[:60]}"

    db.commit()
    db.refresh(consultation)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="SAVE_CONSULTATION",
        resource="CONSULTATION",
        resource_id=consultation.id,
        details=f"Consulta ({consultation.status}) registrada para {consultation.patient_name}",
    )
    db.add(audit)
    db.commit()

    return consultation
