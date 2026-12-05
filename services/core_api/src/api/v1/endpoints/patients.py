from typing import List, Optional
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from ....db.session import get_db
from ....models.patient import Patient
from ....models.user import User
from ....models.audit import AuditLog
from ....schemas.patient import PatientCreate, PatientOut, PatientUpdate
from .auth import get_current_user, resolve_linked_patient_id

router = APIRouter()


@router.get("", response_model=List[PatientOut])
def get_patients(
    query: Optional[str] = Query(None, description="Buscar por nombre, RUT o N° Ficha"),
    skip: int = 0,
    limit: int = 50,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    q = db.query(Patient)
    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        if not own_pid:
            return []
        q = q.filter(Patient.id == own_pid)
    if query:
        pattern = f"%{query}%"
        q = q.filter(
            (Patient.first_name.ilike(pattern))
            | (Patient.last_name.ilike(pattern))
            | (Patient.national_id.ilike(pattern))
            | (Patient.medical_record_number.ilike(pattern))
        )
    return q.order_by(Patient.created_at.desc()).offset(skip).limit(limit).all()


@router.post("", response_model=PatientOut)
def create_patient(
    patient_in: PatientCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if current_user.role == "patient":
        raise HTTPException(status_code=403, detail="El rol paciente no está autorizado para dar de alta expedientes clínicos.")
    existing = (
        db.query(Patient)
        .filter(
            (Patient.national_id == patient_in.national_id)
            | (Patient.medical_record_number == patient_in.medical_record_number)
        )
        .first()
    )
    if existing:
        raise HTTPException(
            status_code=400,
            detail="Ya existe un paciente con este RUT o N° de Ficha.",
        )

    data = patient_in.model_dump(exclude_none=True)
    patient = Patient(**data)
    db.add(patient)
    db.commit()
    db.refresh(patient)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="CREATE_PATIENT",
        resource="PATIENT",
        resource_id=patient.id,
        details=f"Alta de paciente en PostgreSQL: {patient.first_name} {patient.last_name}",
    )
    db.add(audit)
    db.commit()

    return patient


@router.get("/{patient_id}", response_model=PatientOut)
def get_patient_detail(
    patient_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        if own_pid and patient_id != own_pid:
            raise HTTPException(status_code=403, detail="No autorizado para consultar el expediente de otro paciente.")
    patient = db.query(Patient).filter(Patient.id == patient_id).first()
    if not patient:
        raise HTTPException(status_code=404, detail="Paciente no encontrado.")
    return patient


@router.put("/{patient_id}", response_model=PatientOut)
def update_patient(
    patient_id: str,
    patient_in: PatientUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    patient = db.query(Patient).filter(Patient.id == patient_id).first()
    if not patient:
        raise HTTPException(status_code=404, detail="Paciente no encontrado.")

    update_data = patient_in.model_dump(exclude_unset=True)
    for field, value in update_data.items():
        setattr(patient, field, value)

    patient.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(patient)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="UPDATE_PATIENT",
        resource="PATIENT",
        resource_id=patient.id,
        details=f"Actualización de paciente en PostgreSQL: {patient.first_name} {patient.last_name}",
    )
    db.add(audit)
    db.commit()
    return patient


@router.delete("/{patient_id}")
def delete_patient(
    patient_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if current_user.role == "patient":
        raise HTTPException(status_code=403, detail="No autorizado para eliminar expedientes clínicos.")
    patient = db.query(Patient).filter(Patient.id == patient_id).first()
    if not patient:
        raise HTTPException(status_code=404, detail="Paciente no encontrado.")

    full_name = f"{patient.first_name} {patient.last_name}"
    db.delete(patient)
    db.commit()

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="DELETE_PATIENT",
        resource="PATIENT",
        resource_id=patient_id,
        details=f"Baja/eliminación de paciente en PostgreSQL: {full_name}",
    )
    db.add(audit)
    db.commit()
    return {"status": "deleted", "id": patient_id}
