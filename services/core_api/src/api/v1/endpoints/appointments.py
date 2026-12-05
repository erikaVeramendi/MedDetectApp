from datetime import datetime
from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from ....db.session import get_db
from ....models.appointment import Appointment
from ....models.notification import AppNotification
from ....models.patient import Patient
from ....models.user import User
from ....models.audit import AuditLog
from ....schemas.appointment import AppointmentCreate, AppointmentOut, AppointmentUpdate
from .auth import get_current_user, resolve_linked_patient_id

router = APIRouter()


def _resolve_patient_for_appointment(db: Session, requested_id: Optional[str], current_user: User) -> Patient:
    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        if not own_pid:
            raise HTTPException(status_code=403, detail="Su cuenta de paciente no tiene un expediente vinculado.")
        if requested_id and requested_id not in (own_pid, current_user.id, current_user.email):
            raise HTTPException(status_code=403, detail="No está autorizado para operar sobre citas de otro paciente.")
        pat = db.query(Patient).filter(Patient.id == own_pid).first()
        if not pat:
            raise HTTPException(status_code=404, detail="Expediente de paciente no encontrado.")
        return pat

    if requested_id:
        pat = (
            db.query(Patient)
            .filter(
                (Patient.id == requested_id)
                | (Patient.medical_record_number == requested_id)
                | (Patient.national_id == requested_id)
            )
            .first()
        )
        if pat:
            return pat
    fallback = db.query(Patient).order_by(Patient.created_at.asc()).first()
    if not fallback:
        raise HTTPException(status_code=404, detail="No existen pacientes registrados.")
    return fallback


@router.get("", response_model=List[AppointmentOut])
def list_appointments(
    patient_id: Optional[str] = Query(None),
    doctor_id: Optional[str] = Query(None),
    status: Optional[str] = Query(None),
    date_from: Optional[str] = Query(None),
    date_to: Optional[str] = Query(None),
    upcoming_only: bool = Query(False),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    q = db.query(Appointment)

    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        if not own_pid:
            return []
        if patient_id and patient_id not in (own_pid, current_user.id, current_user.email):
            raise HTTPException(status_code=403, detail="Acceso denegado a citas de otro paciente.")
        q = q.filter(Appointment.patient_id == own_pid)
    elif patient_id:
        q = q.filter(Appointment.patient_id == patient_id)

    if doctor_id:
        q = q.filter(Appointment.doctor_id == doctor_id)
    if status:
        q = q.filter(Appointment.status == status)
    if upcoming_only:
        q = q.filter(Appointment.scheduled_at >= datetime.utcnow(), Appointment.status != "cancelled")
    if date_from:
        try:
            dt_from = datetime.fromisoformat(date_from.replace("Z", "+00:00")).replace(tzinfo=None)
            q = q.filter(Appointment.scheduled_at >= dt_from)
        except Exception:
            pass
    if date_to:
        try:
            dt_to = datetime.fromisoformat(date_to.replace("Z", "+00:00")).replace(tzinfo=None)
            q = q.filter(Appointment.scheduled_at <= dt_to)
        except Exception:
            pass

    return q.order_by(Appointment.scheduled_at.asc()).all()


@router.post("", response_model=AppointmentOut)
def create_appointment(
    payload: AppointmentCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    patient = _resolve_patient_for_appointment(db, payload.patient_id, current_user)
    full_name = f"{patient.first_name} {patient.last_name}".strip()

    default_status = "requested" if current_user.role == "patient" else "confirmed"
    sched = payload.scheduled_at.replace(tzinfo=None) if payload.scheduled_at.tzinfo else payload.scheduled_at

    appt = Appointment(
        id=(payload.id or "").strip() or None,
        patient_id=patient.id,
        patient_name=payload.patient_name or full_name,
        doctor_id=payload.doctor_id or (current_user.id if current_user.role == "doctor" else "usr_doc_001"),
        doctor_name=payload.doctor_name or (current_user.full_name if current_user.role == "doctor" else "Dra. Camila Valenzuela"),
        specialty=payload.specialty or "Neumología y Patologías Respiratorias",
        institution=payload.institution or "Hospital Clínico Central • Policlínico de Tórax",
        scheduled_at=sched,
        reason=payload.reason.strip(),
        modality=payload.modality or "Presencial",
        status=payload.status or default_status,
        notes=payload.notes,
        created_by_role=current_user.role,
        channel=payload.channel or "mobile",
    )
    db.add(appt)

    # Generar notificación cruzada para sincronizar Web y Móvil
    if current_user.role == "patient":
        db.add(
            AppNotification(
                recipient_role="doctor",
                patient_id=patient.id,
                title=f"Nueva solicitud de cita: {full_name}",
                message=f"Motivo: {appt.reason} • Fecha solicitada: {sched.strftime('%d/%m/%Y %H:%M')}.",
                category="appointment",
                target_route="/consultations",
                is_read=False,
            )
        )
    else:
        db.add(
            AppNotification(
                recipient_role="patient",
                patient_id=patient.id,
                title="Nueva cita médica programada",
                message=f"Cita con {appt.doctor_name} el {sched.strftime('%d/%m/%Y a las %H:%M')} ({appt.modality}).",
                category="appointment",
                target_route="/patient/consultations",
                is_read=False,
            )
        )

    db.commit()
    db.refresh(appt)

    db.add(
        AuditLog(
            user_id=current_user.id,
            user_email=current_user.email,
            user_role=current_user.role,
            action="CREATE_APPOINTMENT",
            resource="APPOINTMENT",
            resource_id=appt.id,
            details=f"Cita ({appt.status}) creada vía {appt.channel} para {full_name} el {sched.strftime('%Y-%m-%d %H:%M')}",
        )
    )
    db.commit()
    return appt


@router.put("/{appointment_id}", response_model=AppointmentOut)
def update_appointment(
    appointment_id: str,
    payload: AppointmentUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    appt = db.query(Appointment).filter(Appointment.id == appointment_id).first()
    if not appt:
        raise HTTPException(status_code=404, detail="Cita médica no encontrada.")

    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        if appt.patient_id != own_pid:
            raise HTTPException(status_code=403, detail="No tiene permiso para modificar esta cita.")
        if payload.status == "completed":
            raise HTTPException(status_code=403, detail="Solo el profesional médico puede marcar una cita como completada.")

    if payload.scheduled_at is not None:
        appt.scheduled_at = (
            payload.scheduled_at.replace(tzinfo=None)
            if payload.scheduled_at.tzinfo
            else payload.scheduled_at
        )
    if payload.reason is not None:
        appt.reason = payload.reason.strip()
    if payload.modality is not None:
        appt.modality = payload.modality
    if payload.status is not None:
        appt.status = payload.status
    if payload.notes is not None:
        appt.notes = payload.notes
    if payload.channel is not None:
        appt.channel = payload.channel

    appt.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(appt)

    db.add(
        AuditLog(
            user_id=current_user.id,
            user_email=current_user.email,
            user_role=current_user.role,
            action="UPDATE_APPOINTMENT",
            resource="APPOINTMENT",
            resource_id=appt.id,
            details=f"Cita actualizada a estado '{appt.status}' vía {appt.channel} ({appt.patient_name})",
        )
    )
    db.commit()
    return appt
