import os
import time
import urllib.request
from typing import List, Dict, Any
from fastapi import APIRouter, Depends, HTTPException, Body
from sqlalchemy import text
from sqlalchemy.orm import Session

from ....core.config import settings
from ....db.session import get_db, active_database_url
from ....core.security import get_password_hash
from ....models.user import User
from ....models.patient import Patient
from ....models.study import ImageStudy
from ....models.consultation import Consultation
from ....models.lab_order import LabOrder, LabIncident
from ....models.audit import AuditLog
from ....schemas.user import UserOut
from .auth import get_current_user

router = APIRouter()


def _compute_dir_telemetry(folder_path: str) -> tuple[int, int]:
    """Retorna (total_bytes, file_count) caminando recursivamente por folder_path."""
    total_bytes = 0
    file_count = 0
    if not os.path.exists(folder_path):
        return 0, 0
    for root, _, files in os.walk(folder_path):
        for fname in files:
            fpath = os.path.join(root, fname)
            try:
                if os.path.isfile(fpath):
                    total_bytes += os.path.getsize(fpath)
                    file_count += 1
            except OSError:
                pass
    return total_bytes, file_count


def _probe_http_service(name: str, endpoint: str) -> Dict[str, Any]:
    t0 = time.perf_counter()
    try:
        req = urllib.request.Request(endpoint, method="GET")
        with urllib.request.urlopen(req, timeout=1.5) as resp:
            status_code = resp.status
        elapsed_ms = round((time.perf_counter() - t0) * 1000.0, 1)
        is_ok = 200 <= status_code < 400
        return {
            "name": name,
            "service": name,
            "status": "Operativo" if is_ok else "Desconectado",
            "latency_ms": elapsed_ms,
            "endpoint": endpoint,
        }
    except Exception:
        elapsed_ms = round((time.perf_counter() - t0) * 1000.0, 1)
        return {
            "name": name,
            "service": name,
            "status": "Desconectado",
            "latency_ms": elapsed_ms,
            "endpoint": endpoint,
        }


@router.get("/metrics")
def get_institutional_metrics(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    t_core_start = time.perf_counter()

    total_patients = db.query(Patient).count()
    total_consultations = db.query(Consultation).count()
    total_studies = db.query(ImageStudy).count()
    validated_studies = (
        db.query(ImageStudy)
        .filter(ImageStudy.doctor_validation_status.in_(["validated", "refuted"]))
        .count()
    )
    pending_studies = (
        db.query(ImageStudy)
        .filter(ImageStudy.doctor_validation_status == "pending")
        .count()
    )
    convalidation_rate = (
        round((validated_studies / total_studies) * 100.0, 1)
        if total_studies > 0
        else 0.0
    )

    total_lab_orders = db.query(LabOrder).count()
    pending_lab_orders = (
        db.query(LabOrder).filter(LabOrder.status != "validado").count()
    )
    total_incidents = db.query(LabIncident).count()
    active_users = db.query(User).filter(User.is_active == True).count()  # noqa: E712
    total_users = db.query(User).count()
    total_audit_logs = db.query(AuditLog).count()

    # Telemetría real de almacenamiento en disco y base de datos
    radio_bytes, radio_files = _compute_dir_telemetry(os.path.join(".", "storage", "radiographs"))
    docs_bytes, docs_files = _compute_dir_telemetry(os.path.join(".", "storage", "documents"))

    db_bytes = 0
    t_pg_start = time.perf_counter()
    pg_status = "Operativo"
    try:
        db.execute(text("SELECT 1"))
        pg_latency_ms = round((time.perf_counter() - t_pg_start) * 1000.0, 1)
        if active_database_url.startswith("postgresql"):
            row = db.execute(text("SELECT pg_database_size(current_database())")).fetchone()
            if row and row[0] is not None:
                db_bytes = int(row[0])
        elif os.path.exists("./meddetect_clinical.db"):
            db_bytes = os.path.getsize("./meddetect_clinical.db")
    except Exception:
        pg_status = "Desconectado"
        pg_latency_ms = round((time.perf_counter() - t_pg_start) * 1000.0, 1)

    db_size_mb = round(db_bytes / (1024.0 * 1024.0), 2)
    radiographs_size_mb = round(radio_bytes / (1024.0 * 1024.0), 2)
    documents_size_mb = round(docs_bytes / (1024.0 * 1024.0), 2)
    total_used_mb = round(db_size_mb + radiographs_size_mb + documents_size_mb, 2)
    file_count = radio_files + docs_files

    storage_telemetry = {
        "db_size_mb": db_size_mb,
        "radiographs_size_mb": radiographs_size_mb,
        "documents_size_mb": documents_size_mb,
        "total_used_mb": total_used_mb,
        "file_count": file_count,
        "radiographs_count": radio_files,
        "documents_count": docs_files,
    }

    core_latency_ms = round((time.perf_counter() - t_core_start) * 1000.0, 1)
    pg_probe = {
        "name": "PostgreSQL 16",
        "service": "PostgreSQL 16",
        "status": pg_status,
        "latency_ms": pg_latency_ms,
        "endpoint": f"{settings.POSTGRES_HOST}:{settings.POSTGRES_PORT}/{settings.POSTGRES_DB}",
    }
    core_probe = {
        "name": "Core API :8000",
        "service": "Core API :8000",
        "status": "Operativo",
        "latency_ms": core_latency_ms,
        "endpoint": "http://127.0.0.1:8000/health",
    }
    vision_probe = _probe_http_service(
        "Visión IA Radiológica :8001", "http://127.0.0.1:8001/health"
    )
    nlp_probe = _probe_http_service(
        "Voz y NLP Clínico :8002", "http://127.0.0.1:8002/health"
    )
    service_probes = [pg_probe, core_probe, vision_probe, nlp_probe]

    return {
        "total_patients": total_patients,
        "total_consultations": total_consultations,
        "total_studies": total_studies,
        "total_studies_processed": total_studies,
        "validated_studies": validated_studies,
        "validated_by_doctors": validated_studies,
        "pending_studies": pending_studies,
        "pending_ai_validation": pending_studies,
        "convalidation_rate": convalidation_rate,
        "total_lab_orders": total_lab_orders,
        "pending_lab_orders": pending_lab_orders,
        "total_incidents": total_incidents,
        "active_users": active_users,
        "total_users": total_users,
        "total_audit_logs": total_audit_logs,
        "storage_telemetry": storage_telemetry,
        "service_probes": service_probes,
        "system_status": "healthy" if pg_status == "Operativo" else "degraded",
    }


@router.get("/audit-logs")
def get_audit_logs(
    skip: int = 0,
    limit: int = 100,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    logs = (
        db.query(AuditLog)
        .order_by(AuditLog.created_at.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )
    return [
        {
            "id": log.id,
            "user_email": log.user_email,
            "user_role": log.user_role,
            "action": log.action,
            "resource": log.resource,
            "resource_id": log.resource_id,
            "details": log.details,
            "timestamp": log.created_at.isoformat(),
        }
        for log in logs
    ]


@router.get("/users", response_model=List[UserOut])
def get_system_users(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    return db.query(User).order_by(User.created_at.asc()).all()


@router.post("/users", response_model=UserOut)
def create_system_user(
    payload: Dict[str, Any] = Body(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    email = (payload.get("email") or "").strip().lower()
    if not email:
        raise HTTPException(status_code=400, detail="Correo electrónico obligatorio.")
    existing = db.query(User).filter(User.email.ilike(email)).first()
    if existing:
        return existing

    requested_id = (payload.get("id") or "").strip() or None
    role = (payload.get("role") or "doctor").strip().lower()
    institution = (
        payload.get("institution")
        or payload.get("department")
        or payload.get("specialty")
        or "Hospital Clínico Central"
    )

    new_user = User(
        id=requested_id,
        email=email,
        full_name=payload.get("full_name") or "Usuario Institucional",
        hashed_password=get_password_hash(payload.get("password") or "MedDetect2026!"),
        role=role,
        institution=institution,
        medical_license=payload.get("medical_license"),
        is_active=bool(payload.get("is_active", True)),
    )
    db.add(new_user)
    db.commit()
    db.refresh(new_user)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="CREATE_USER_ACCOUNT",
        resource="USER",
        resource_id=new_user.id,
        details=f"Cuenta creada para {new_user.full_name} ({new_user.email}) con rol '{new_user.role}'",
    )
    db.add(audit)
    db.commit()
    return new_user


@router.put("/users/{user_id}/status", response_model=UserOut)
def update_user_status(
    user_id: str,
    payload: Dict[str, Any] = Body(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    user = db.query(User).filter((User.id == user_id) | (User.email == user_id)).first()
    if not user:
        raise HTTPException(status_code=404, detail="Usuario no encontrado.")

    is_active = bool(payload.get("is_active", True))
    reason = payload.get("reason", "")
    user.is_active = is_active
    db.commit()
    db.refresh(user)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="REACTIVATE_USER_ACCOUNT" if is_active else "SUSPEND_USER_ACCOUNT",
        resource="USER",
        resource_id=user.id,
        details=f"Estado de {user.full_name} cambiado a {'Activo' if is_active else 'Suspendido'}. {reason}".strip(),
    )
    db.add(audit)
    db.commit()
    return user


@router.post("/audit-logs")
def create_audit_log_entry(
    payload: Dict[str, Any] = Body(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    audit = AuditLog(
        user_id=current_user.id,
        user_email=payload.get("user_email") or current_user.email,
        user_role=payload.get("user_role") or current_user.role,
        action=payload.get("action", "SYSTEM_EVENT"),
        resource=payload.get("resource", "PLATFORM"),
        resource_id=payload.get("resource_id"),
        details=payload.get("details", ""),
    )
    db.add(audit)
    db.commit()
    db.refresh(audit)
    return {
        "id": audit.id,
        "user_email": audit.user_email,
        "user_role": audit.user_role,
        "action": audit.action,
        "resource": audit.resource,
        "resource_id": audit.resource_id,
        "details": audit.details,
        "timestamp": audit.created_at.isoformat(),
    }
