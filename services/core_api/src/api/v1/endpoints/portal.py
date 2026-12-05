import base64
import hashlib
import os
import re
from datetime import datetime
from typing import Any, Dict, List, Optional
from fastapi import APIRouter, Body, Depends, HTTPException, Request
from sqlalchemy.orm import Session

from ....db.session import get_db
from ....db.init_db import write_clinical_pdf_file
from ....models.patient import Patient
from ....models.consultation import Consultation
from ....models.study import ImageStudy
from ....models.lab_order import LabOrder
from ....models.portal import PatientSymptomLog, PatientDocument
from ....models.appointment import Appointment
from ....models.notification import AppNotification
from ....models.user import User
from ....models.audit import AuditLog
from ....schemas.patient import PatientOut
from ....schemas.consultation import ConsultationOut
from ....schemas.portal import PatientSymptomLogOut, PatientDocumentOut
from ....schemas.appointment import AppointmentOut
from .auth import get_current_user, resolve_linked_patient_id
from .lab_orders import _order_to_out
from .studies import _study_to_out

router = APIRouter()

DOCUMENTS_DIR = os.path.join(".", "storage", "documents")


def _resolve_patient(db: Session, patient_id: str) -> Patient:
    """
    Resuelve un paciente por ID directo, N° de historia clínica, RUT, email,
    o mapeo desde la cuenta de usuario del portal del paciente (usr_pat_001 -> pat_004).
    """
    clean_id = (patient_id or "").strip()
    patient = (
        db.query(Patient)
        .filter(
            (Patient.id == clean_id)
            | (Patient.medical_record_number == clean_id)
            | (Patient.national_id == clean_id)
            | (Patient.email == clean_id)
        )
        .first()
    )
    if patient:
        return patient

    if clean_id in ("usr_pat_001", "paciente.carlos@meddetect.org"):
        patient = db.query(Patient).filter(Patient.id == "pat_004").first()
        if patient:
            return patient

    # Si se pasó un user_id de rol patient, buscar coincidencia por nombre o email
    user = db.query(User).filter(User.id == clean_id).first()
    if user:
        patient = db.query(Patient).filter(Patient.email.ilike(user.email)).first()
        if patient:
            return patient

    raise HTTPException(status_code=404, detail=f"Paciente '{patient_id}' no encontrado en PostgreSQL.")


def _sanitize_filename(name: str) -> str:
    cleaned = re.sub(r"[^A-Za-z0-9._-]+", "_", name.strip())
    return cleaned or f"documento_{datetime.utcnow().strftime('%Y%m%d_%H%M%S')}.pdf"


def _enforce_portal_access(db: Session, current_user: User, resolved_patient: Patient) -> None:
    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        if own_pid and resolved_patient.id != own_pid:
            raise HTTPException(
                status_code=403,
                detail="Acceso denegado: solo puede consultar o registrar información de su propio expediente clínico.",
            )


@router.get("/{patient_id}/summary")
@router.get("/patient/{patient_id}/summary")
def get_patient_portal_summary(
    patient_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    patient = _resolve_patient(db, patient_id)
    _enforce_portal_access(db, current_user, patient)
    pid = patient.id
    full_name = f"{patient.first_name} {patient.last_name}".strip()

    consultations = (
        db.query(Consultation)
        .filter(Consultation.patient_id == pid)
        .order_by(Consultation.created_at.desc())
        .all()
    )
    studies = (
        db.query(ImageStudy)
        .filter(ImageStudy.patient_id == pid)
        .order_by(ImageStudy.created_at.desc())
        .all()
    )
    lab_orders = (
        db.query(LabOrder)
        .filter(
            (LabOrder.patient_id == pid)
            | (LabOrder.patient_clinical_id == patient.medical_record_number)
        )
        .order_by(LabOrder.request_date.desc())
        .all()
    )
    symptom_logs = (
        db.query(PatientSymptomLog)
        .filter(PatientSymptomLog.patient_id == pid)
        .order_by(PatientSymptomLog.logged_at.desc())
        .all()
    )
    documents = (
        db.query(PatientDocument)
        .filter(PatientDocument.patient_id == pid)
        .order_by(PatientDocument.uploaded_at.desc())
        .all()
    )

    appointments = (
        db.query(Appointment)
        .filter(Appointment.patient_id == pid)
        .order_by(Appointment.scheduled_at.asc())
        .all()
    )
    notifications = (
        db.query(AppNotification)
        .filter(
            (AppNotification.recipient_role == "patient")
            & ((AppNotification.patient_id == pid) | (AppNotification.patient_id.is_(None)))
        )
        .order_by(AppNotification.created_at.desc())
        .limit(30)
        .all()
    )

    patient_out = PatientOut.model_validate(patient).model_dump(mode="json")
    patient_out["full_name"] = full_name
    studies_dump = [
        _study_to_out(s, db, {pid: full_name}).model_dump(mode="json")
        for s in studies
    ]

    return {
        "patient": patient_out,
        "profile": patient_out,
        "consultations": [
            ConsultationOut.model_validate(c).model_dump(mode="json")
            for c in consultations
        ],
        "image_studies": studies_dump,
        "studies": studies_dump,
        "lab_orders": [
            _order_to_out(o).model_dump(mode="json")
            for o in lab_orders
        ],
        "symptom_logs": [
            PatientSymptomLogOut.model_validate(log).model_dump(mode="json")
            for log in symptom_logs
        ],
        "documents": [
            PatientDocumentOut.model_validate(doc).model_dump(mode="json")
            for doc in documents
        ],
        "appointments": [
            AppointmentOut.model_validate(a).model_dump(mode="json")
            for a in appointments
        ],
        "notifications": [
            {
                "id": n.id,
                "title": n.title,
                "message": n.message,
                "category": n.category,
                "target_route": n.target_route,
                "is_read": n.is_read,
                "created_at": n.created_at.isoformat() if n.created_at else None,
            }
            for n in notifications
        ],
    }


@router.put("/{patient_id}/profile")
@router.put("/patient/{patient_id}/profile")
def update_patient_portal_profile(
    patient_id: str,
    payload: Dict[str, Any] = Body(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    patient = _resolve_patient(db, patient_id)

    editable_fields = [
        "phone",
        "address",
        "email",
        "allergy_notes",
        "occupational_exposure",
        "first_name",
        "last_name",
    ]
    updated_keys: List[str] = []
    for field in editable_fields:
        if field in payload and payload[field] is not None:
            setattr(patient, field, str(payload[field]).strip())
            updated_keys.append(field)

    patient.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(patient)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="UPDATE_PATIENT_PORTAL_PROFILE",
        resource="PATIENT",
        resource_id=patient.id,
        details=f"Perfil de portal actualizado para {patient.first_name} {patient.last_name} ({', '.join(updated_keys)})",
    )
    db.add(audit)
    db.commit()

    patient_data = PatientOut.model_validate(patient).model_dump(mode="json")
    patient_data["full_name"] = f"{patient.first_name} {patient.last_name}".strip()
    patient_data["patient"] = dict(patient_data)
    return patient_data


@router.get("/{patient_id}/symptom-logs", response_model=List[PatientSymptomLogOut])
@router.get("/patient/{patient_id}/symptom-logs", response_model=List[PatientSymptomLogOut])
def get_patient_symptom_logs(
    patient_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    patient = _resolve_patient(db, patient_id)
    return (
        db.query(PatientSymptomLog)
        .filter(PatientSymptomLog.patient_id == patient.id)
        .order_by(PatientSymptomLog.logged_at.desc())
        .all()
    )


@router.post("/{patient_id}/symptom-logs", response_model=PatientSymptomLogOut)
@router.post("/patient/{patient_id}/symptom-logs", response_model=PatientSymptomLogOut)
def create_patient_symptom_log(
    patient_id: str,
    payload: Dict[str, Any] = Body(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    patient = _resolve_patient(db, patient_id)
    _enforce_portal_access(db, current_user, patient)

    dyspnea_mmrc = int(payload.get("dyspnea_mmrc", payload.get("mmrc_grade", 1)))
    intensity_score = int(payload.get("intensity_score", 3))
    raw_symptoms = payload.get("symptoms")
    sym_prefix = ""
    if isinstance(raw_symptoms, list) and raw_symptoms:
        sym_prefix = "Síntomas: " + ", ".join(str(x) for x in raw_symptoms) + ". "
    cough_level = str(payload.get("cough_level") or "Leve").strip()
    fever_present = bool(payload.get("fever_present", False))
    perceived_evolution = str(payload.get("perceived_evolution") or "Estable").strip()
    raw_obs = payload.get("notes") or payload.get("observations") or ""
    notes = f"{sym_prefix}{raw_obs}".strip() or None
    source = str(payload.get("source") or "manual").strip()

    logged_at = datetime.utcnow()
    if payload.get("logged_at"):
        try:
            raw_dt = str(payload["logged_at"]).replace("Z", "+00:00")
            logged_at = datetime.fromisoformat(raw_dt).replace(tzinfo=None)
        except Exception:
            pass

    log_entry = PatientSymptomLog(
        id=(payload.get("id") or "").strip() or None,
        patient_id=patient.id,
        logged_at=logged_at,
        dyspnea_mmrc=max(0, min(4, dyspnea_mmrc)),
        intensity_score=max(1, min(10, intensity_score)),
        cough_level=cough_level,
        fever_present=fever_present,
        perceived_evolution=perceived_evolution,
        notes=notes,
        source=source,
    )
    db.add(log_entry)

    # Actualizar estado de seguimiento del paciente en tiempo real
    now = datetime.utcnow()
    patient.last_consultation_date = now
    patient.updated_at = now
    if fever_present or dyspnea_mmrc >= 3 or intensity_score >= 7:
        patient.tracking_status = f"Alerta sintomática (mMRC {dyspnea_mmrc}, EVA {intensity_score}/10)"
        db.add(
            AppNotification(
                recipient_role="doctor",
                patient_id=patient.id,
                title=f"Alerta sintomática reportada: {patient.first_name} {patient.last_name}",
                message=f"mMRC {dyspnea_mmrc}, Intensidad {intensity_score}/10, Tos {cough_level}. {notes or ''}".strip(),
                category="alert",
                target_route=f"/patients/{patient.id}",
                is_read=False,
            )
        )
    elif perceived_evolution.lower().startswith("mejor"):
        patient.tracking_status = f"En mejoría clínica (mMRC {dyspnea_mmrc})"
    elif perceived_evolution.lower().startswith("empeor"):
        patient.tracking_status = f"Vigilancia estrecha (mMRC {dyspnea_mmrc})"
    else:
        patient.tracking_status = f"Estable en seguimiento (mMRC {dyspnea_mmrc})"

    patient.last_clinical_activity = (
        f"Autoreporte ({source}): {perceived_evolution}, Disnea mMRC {dyspnea_mmrc}, Tos {cough_level}"
    )

    db.commit()
    db.refresh(log_entry)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="LOG_PATIENT_SYMPTOMS",
        resource="SYMPTOM_LOG",
        resource_id=log_entry.id,
        details=(
            f"Registro sintomático ({source}) para {patient.first_name} {patient.last_name}: "
            f"mMRC={log_entry.dyspnea_mmrc}, Intensidad={log_entry.intensity_score}/10, "
            f"Tos={log_entry.cough_level}, Fiebre={'Sí' if log_entry.fever_present else 'No'}, "
            f"Evolución={log_entry.perceived_evolution}"
        ),
    )
    db.add(audit)
    db.commit()

    return log_entry


@router.get("/{patient_id}/documents", response_model=List[PatientDocumentOut])
@router.get("/patient/{patient_id}/documents", response_model=List[PatientDocumentOut])
def get_patient_documents(
    patient_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    patient = _resolve_patient(db, patient_id)
    return (
        db.query(PatientDocument)
        .filter(PatientDocument.patient_id == patient.id)
        .order_by(PatientDocument.uploaded_at.desc())
        .all()
    )


@router.post("/{patient_id}/documents", response_model=PatientDocumentOut)
@router.post("/patient/{patient_id}/documents", response_model=PatientDocumentOut)
async def upload_patient_document(
    patient_id: str,
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """
    Soporta tanto multipart/form-data (UploadFile) como application/json (con file_base64 o metadatos),
    almacenando el archivo real en ./storage/documents/ y registrando la fila en patient_documents.
    """
    patient = _resolve_patient(db, patient_id)
    os.makedirs(DOCUMENTS_DIR, exist_ok=True)

    content_type = (request.headers.get("content-type") or "").lower()
    file_bytes: Optional[bytes] = None
    orig_filename = ""
    title = ""
    category = "Documento Paciente"
    file_format = "PDF"
    uploaded_by = f"{patient.first_name} {patient.last_name}".strip()
    doc_id: Optional[str] = None

    if "multipart/form-data" in content_type:
        form = await request.form()
        upload_obj = form.get("file")
        title = str(form.get("title") or "").strip()
        category = str(form.get("category") or "Documento Paciente").strip()
        uploaded_by = str(form.get("uploaded_by") or uploaded_by).strip()
        if upload_obj is not None and hasattr(upload_obj, "read"):
            file_bytes = await upload_obj.read()
            orig_filename = getattr(upload_obj, "filename", None) or "documento_portal.pdf"
    else:
        try:
            body: Dict[str, Any] = await request.json()
        except Exception:
            body = {}
        doc_id = (body.get("id") or "").strip() or None
        title = str(body.get("title") or body.get("name") or "").strip()
        category = str(body.get("category") or "Documento Paciente").strip()
        file_format = str(body.get("file_format") or body.get("format") or "").strip().upper()
        uploaded_by = str(body.get("uploaded_by") or uploaded_by).strip()
        orig_filename = str(
            body.get("file_name")
            or body.get("filename")
            or f"{_sanitize_filename(title or 'documento')}.pdf"
        )
        b64_data = body.get("file_base64") or body.get("content_base64") or body.get("base64")
        if b64_data and isinstance(b64_data, str):
            raw_b64 = b64_data.split(",", 1)[1] if "," in b64_data and b64_data.startswith("data:") else b64_data
            try:
                file_bytes = base64.b64decode(raw_b64)
            except Exception:
                file_bytes = None

    if not orig_filename:
        orig_filename = f"doc_{datetime.utcnow().strftime('%Y%m%d_%H%M%S')}.pdf"
    if not title:
        title = os.path.splitext(orig_filename)[0].replace("_", " ").strip() or "Documento Clínico Adjunto"

    ext = os.path.splitext(orig_filename)[1].lstrip(".").upper()
    if not file_format:
        file_format = ext if ext else "PDF"
    if not os.path.splitext(orig_filename)[1]:
        orig_filename = f"{orig_filename}.{file_format.lower()}"

    digest_prefix = hashlib.sha256(
        (file_bytes or f"{patient.id}:{title}:{datetime.utcnow().isoformat()}".encode("utf-8"))
    ).hexdigest()[:10]
    safe_filename = f"{digest_prefix}_{_sanitize_filename(orig_filename)}"
    disk_path = os.path.join(DOCUMENTS_DIR, safe_filename)

    if file_bytes:
        with open(disk_path, "wb") as f:
            f.write(file_bytes)
        size_bytes = len(file_bytes)
    else:
        size_bytes = write_clinical_pdf_file(
            disk_path,
            title=title,
            patient_name=f"{patient.first_name} {patient.last_name} ({patient.medical_record_number})",
            summary_lines=[
                f"Categoria: {category}",
                f"Cargado por: {uploaded_by}",
                f"Archivo original: {orig_filename}",
                "Documento clinico registrado en el repositorio persistente de MedDetect.",
            ],
        )

    doc_row = PatientDocument(
        id=doc_id,
        patient_id=patient.id,
        title=title,
        category=category,
        file_format=file_format,
        file_path=f"/media/documents/{safe_filename}",
        size_bytes=size_bytes,
        uploaded_at=datetime.utcnow(),
        uploaded_by=uploaded_by,
    )
    db.add(doc_row)

    patient.last_clinical_activity = f"Documento adjunto ({category}): {title[:55]}"
    patient.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(doc_row)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="UPLOAD_PATIENT_DOCUMENT",
        resource="PATIENT_DOCUMENT",
        resource_id=doc_row.id,
        details=(
            f"Documento '{doc_row.title}' ({doc_row.file_format}, {doc_row.size_bytes} bytes) "
            f"almacenado para {patient.first_name} {patient.last_name}"
        ),
    )
    db.add(audit)
    db.commit()

    return doc_row
