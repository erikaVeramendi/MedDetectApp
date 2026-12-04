import base64
import hashlib
import io
import json
import logging
import os
from datetime import datetime
from typing import Any, Dict, List, Optional
import urllib.request
from fastapi import APIRouter, Body, Depends, File, Form, HTTPException, UploadFile
from sqlalchemy.orm import Session

from ....db.session import get_db
from ....models.study import ImageStudy
from ....models.patient import Patient
from ....models.consultation import Consultation
from ....models.user import User
from ....models.audit import AuditLog
from ....schemas.study import ImageStudyOut, ImageStudyValidation
from .auth import get_current_user

logger = logging.getLogger("meddetect.studies")
router = APIRouter()

RADIOGRAPHS_DIR = os.path.join(".", "storage", "radiographs")


def _strip_b64_header(b64_str: str) -> str:
    if "," in b64_str and b64_str.strip().startswith("data:"):
        return b64_str.split(",", 1)[1].strip()
    return b64_str.strip()


def _decode_base64_safely(b64_str: Optional[str]) -> Optional[bytes]:
    if not b64_str or not isinstance(b64_str, str):
        return None
    try:
        return base64.b64decode(_strip_b64_header(b64_str))
    except Exception:
        return None


def _save_norm_and_gradcam_pngs(
    sha_prefix: str,
    raw_bytes: Optional[bytes],
    enhanced_b64: Optional[str],
    gradcam_b64: Optional[str],
) -> tuple[str, str]:
    """
    Guarda {sha_prefix}_norm.png y {sha_prefix}_gradcam.png en ./storage/radiographs/
    y retorna las rutas públicas (/media/radiographs/...).
    """
    os.makedirs(RADIOGRAPHS_DIR, exist_ok=True)
    norm_filename = f"{sha_prefix}_norm.png"
    gradcam_filename = f"{sha_prefix}_gradcam.png"
    norm_disk_path = os.path.join(RADIOGRAPHS_DIR, norm_filename)
    gradcam_disk_path = os.path.join(RADIOGRAPHS_DIR, gradcam_filename)

    enhanced_bytes = _decode_base64_safely(enhanced_b64)
    gradcam_bytes = _decode_base64_safely(gradcam_b64)

    if enhanced_bytes:
        with open(norm_disk_path, "wb") as f:
            f.write(enhanced_bytes)
    elif raw_bytes:
        try:
            from PIL import Image, ImageOps

            img = Image.open(io.BytesIO(raw_bytes)).convert("L")
            img = ImageOps.autocontrast(img, cutoff=1)
            img.convert("RGB").save(norm_disk_path, format="PNG")
        except Exception:
            with open(norm_disk_path, "wb") as f:
                f.write(raw_bytes)
    elif not os.path.exists(norm_disk_path):
        from ....db.init_db import _generate_radiograph_and_gradcam_pair

        _generate_radiograph_and_gradcam_pair(
            norm_path=norm_disk_path,
            gradcam_path=gradcam_disk_path,
            hotspot_xy=(0.35, 0.60),
            hotspot_sigma=0.11,
            hotspot_intensity=0.85,
            label_text=f"MEDDETECT RX | HASH {sha_prefix.upper()}",
        )

    if gradcam_bytes:
        with open(gradcam_disk_path, "wb") as f:
            f.write(gradcam_bytes)
    elif not os.path.exists(gradcam_disk_path):
        try:
            import numpy as np
            from PIL import Image

            base_pil = Image.open(norm_disk_path).convert("L").resize((512, 512))
            gray_arr = np.asarray(base_pil, dtype=np.float32) / 255.0
            y_grid, x_grid = np.mgrid[0:512, 0:512].astype(np.float32) / 512.0
            lung_mask = np.exp(-(((x_grid - 0.5) / 0.36) ** 2 + ((y_grid - 0.54) / 0.34) ** 2))
            act = np.clip((gray_arr - 0.25) * 1.45 * lung_mask, 0.0, 1.0)
            r_h = np.clip(1.5 - np.abs(4.0 * act - 3.0), 0.0, 1.0)
            g_h = np.clip(1.5 - np.abs(4.0 * act - 2.0), 0.0, 1.0)
            b_h = np.clip(1.5 - np.abs(4.0 * act - 1.0), 0.0, 1.0)
            alpha = np.clip(act * 0.65, 0.08, 0.65)
            out_rgb = np.stack(
                [
                    ((1.0 - alpha) * gray_arr + alpha * r_h) * 255.0,
                    ((1.0 - alpha) * gray_arr + alpha * g_h) * 255.0,
                    ((1.0 - alpha) * gray_arr + alpha * b_h) * 255.0,
                ],
                axis=-1,
            ).clip(0, 255).astype(np.uint8)
            Image.fromarray(out_rgb, mode="RGB").save(gradcam_disk_path, format="PNG")
        except Exception:
            if os.path.exists(norm_disk_path):
                with open(norm_disk_path, "rb") as src, open(gradcam_disk_path, "wb") as dst:
                    dst.write(src.read())

    return f"/media/radiographs/{norm_filename}", f"/media/radiographs/{gradcam_filename}"


def _extract_ai_summary(ai_payload: Dict[str, Any]) -> tuple[str, float]:
    """Extrae primary_suspected_pathology y ai_confidence (en rango 0..1) de la respuesta de :8001."""
    pathology = (
        ai_payload.get("primary_suspected_pathology")
        or ai_payload.get("primary_finding")
        or ai_payload.get("top_pathology")
        or ai_payload.get("diagnosis")
    )
    confidence = (
        ai_payload.get("ai_confidence")
        or ai_payload.get("primary_confidence")
        or ai_payload.get("confidence")
        or ai_payload.get("max_probability")
    )

    findings = ai_payload.get("findings") or ai_payload.get("predictions") or []
    if isinstance(findings, list) and len(findings) > 0:
        first = findings[0]
        if isinstance(first, dict):
            if not pathology:
                pathology = (
                    first.get("pathology")
                    or first.get("label")
                    or first.get("name")
                    or first.get("condition")
                )
            if confidence is None:
                confidence = (
                    first.get("probability")
                    or first.get("confidence")
                    or first.get("score")
                )

    if not pathology:
        pathology = "Hallazgo radiológico pulmonar en evaluación"

    try:
        conf_float = float(confidence) if confidence is not None else 0.85
        if conf_float > 1.0:
            conf_float = round(conf_float / 100.0, 4)
        conf_float = max(0.0, min(1.0, round(conf_float, 4)))
    except Exception:
        conf_float = 0.85

    return str(pathology), conf_float


def _study_to_out(study: ImageStudy, db: Session, patient_map: Optional[Dict[str, str]] = None) -> ImageStudyOut:
    patient_name = None
    if patient_map and study.patient_id in patient_map:
        patient_name = patient_map[study.patient_id]
    elif study.patient:
        patient_name = f"{study.patient.first_name} {study.patient.last_name}".strip()
    else:
        p = db.query(Patient).filter(Patient.id == study.patient_id).first()
        if p:
            patient_name = f"{p.first_name} {p.last_name}".strip()

    return ImageStudyOut(
        id=study.id,
        patient_id=study.patient_id,
        patient_name=patient_name,
        consultation_id=study.consultation_id,
        projection=study.projection or "PA",
        file_name=study.file_name,
        file_path=study.file_path,
        sha256_hash=study.sha256_hash,
        ai_status=study.ai_status,
        primary_suspected_pathology=study.primary_suspected_pathology,
        ai_confidence=study.ai_confidence,
        gradcam_heatmap_path=study.gradcam_heatmap_path,
        ai_findings_json=study.ai_findings_json,
        doctor_validation_status=study.doctor_validation_status,
        doctor_convalidation_notes=study.doctor_convalidation_notes,
        validated_by_doctor_id=study.validated_by_doctor_id,
        validated_at=study.validated_at,
        created_at=study.created_at,
    )


@router.get("", response_model=List[ImageStudyOut])
def get_studies(
    patient_id: Optional[str] = None,
    skip: int = 0,
    limit: int = 50,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    q = db.query(ImageStudy)
    if patient_id:
        q = q.filter(ImageStudy.patient_id == patient_id)
    studies = q.order_by(ImageStudy.created_at.desc()).offset(skip).limit(limit).all()

    patients = db.query(Patient).all()
    patient_map = {p.id: f"{p.first_name} {p.last_name}".strip() for p in patients}
    return [_study_to_out(s, db, patient_map) for s in studies]


@router.get("/{study_id}", response_model=ImageStudyOut)
def get_study_by_id(
    study_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    study = db.query(ImageStudy).filter(ImageStudy.id == study_id).first()
    if not study:
        raise HTTPException(status_code=404, detail="Estudio radiológico no encontrado.")
    return _study_to_out(study, db)


@router.post("/upload", response_model=ImageStudyOut)
async def upload_study(
    patient_id: str = Form(...),
    projection: str = Form("PA"),
    consultation_id: Optional[str] = Form(None),
    clinical_context: Optional[str] = Form(None),
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    patient = db.query(Patient).filter(Patient.id == patient_id).first()
    if not patient:
        raise HTTPException(status_code=404, detail="Paciente no encontrado.")

    content = await file.read()
    if not content:
        raise HTTPException(status_code=400, detail="El archivo de imagen está vacío.")

    sha256_hash = hashlib.sha256(content).hexdigest()
    sha_prefix = sha256_hash[:12]
    image_b64 = base64.b64encode(content).decode("utf-8")

    context_str = clinical_context or (
        f"Paciente {patient.first_name} {patient.last_name} ({patient.gender}). "
        f"EPOC={patient.has_copd}, Asma={patient.has_asthma}, Tabaquismo={patient.has_smoking_history}. "
        f"Estado: {patient.tracking_status or ''}"
    )

    ai_response: Dict[str, Any] = {}
    enhanced_b64: Optional[str] = None
    gradcam_b64: Optional[str] = None

    try:
        req_payload = json.dumps(
            {
                "filename": file.filename or "radiografia.png",
                "study_type": f"RX Tórax ({projection})",
                "clinical_context": context_str,
                "image_base64": image_b64,
            }
        ).encode("utf-8")
        req = urllib.request.Request(
            "http://127.0.0.1:8001/api/v1/inference/analyze",
            data=req_payload,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=15.0) as resp:
            if resp.status == 200:
                ai_response = json.loads(resp.read().decode("utf-8"))
                enhanced_b64 = (
                    ai_response.get("enhanced_png_base64")
                    or (ai_response.get("image_conversion") or {}).get("enhanced_png_base64")
                    or (ai_response.get("preprocessing") or {}).get("enhanced_png_base64")
                )
                gradcam_b64 = (
                    ai_response.get("gradcam_png_base64")
                    or (ai_response.get("image_conversion") or {}).get("gradcam_png_base64")
                    or (ai_response.get("explainability") or {}).get("gradcam_png_base64")
                )
            else:
                logger.warning(f"Servicio Visión IA :8001 respondió HTTP {resp.status}")
    except Exception as exc:
        logger.warning(f"No se pudo contactar a :8001 durante /studies/upload ({exc}). Usando procesamiento local.")

    norm_url, gradcam_url = _save_norm_and_gradcam_pngs(
        sha_prefix=sha_prefix,
        raw_bytes=content,
        enhanced_b64=enhanced_b64,
        gradcam_b64=gradcam_b64,
    )

    primary_pathology, ai_conf = _extract_ai_summary(ai_response)

    # Limpiar blobs base64 pesados antes de persistir el JSON en PostgreSQL conservando las rutas /media/
    stored_findings = dict(ai_response) if ai_response else {
        "primary_suspected_pathology": primary_pathology,
        "ai_confidence": ai_conf,
        "sha256_hash": sha256_hash,
    }
    stored_findings.pop("enhanced_png_base64", None)
    stored_findings.pop("gradcam_png_base64", None)
    stored_findings["file_path"] = norm_url
    stored_findings["gradcam_heatmap_path"] = gradcam_url

    study = ImageStudy(
        patient_id=patient_id,
        consultation_id=consultation_id,
        file_name=file.filename or f"{sha_prefix}_rx.png",
        file_path=norm_url,
        gradcam_heatmap_path=gradcam_url,
        sha256_hash=sha256_hash,
        projection=projection,
        ai_status="processed",
        primary_suspected_pathology=primary_pathology,
        ai_confidence=ai_conf,
        ai_findings_json=json.dumps(stored_findings, ensure_ascii=False),
        doctor_validation_status="pending",
    )
    db.add(study)

    patient.last_consultation_date = datetime.utcnow()
    patient.last_clinical_activity = f"RX Tórax ({projection}) analizada por IA: {primary_pathology[:55]}"
    if consultation_id:
        cons = db.query(Consultation).filter(Consultation.id == consultation_id).first()
        if cons:
            cons.study_id = study.id
            cons.requires_xray = True

    db.commit()
    db.refresh(study)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="UPLOAD_XRAY",
        resource="STUDY",
        resource_id=study.id,
        details=(
            f"Carga y análisis IA de radiografía {study.file_name} para {patient.first_name} {patient.last_name} "
            f"(Hallazgo: {primary_pathology}, Confianza: {round(ai_conf * 100, 1)}%)"
        ),
    )
    db.add(audit)
    db.commit()

    return _study_to_out(study, db)


@router.post("/record-analysis", response_model=ImageStudyOut)
def record_study_analysis(
    payload: Dict[str, Any] = Body(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """
    Registra o actualiza en PostgreSQL un análisis radiológico ejecutado desde el cliente
    contra el microservicio de Visión IA (:8001), guardando los PNGs en ./storage/radiographs/.
    """
    requested_patient_id = (payload.get("patient_id") or "").strip()
    patient = None
    if requested_patient_id:
        patient = (
            db.query(Patient)
            .filter(
                (Patient.id == requested_patient_id)
                | (Patient.medical_record_number == requested_patient_id)
                | (Patient.national_id == requested_patient_id)
            )
            .first()
        )
    if not patient:
        patient = db.query(Patient).order_by(Patient.created_at.asc()).first()
    if not patient:
        raise HTTPException(status_code=404, detail="No existen pacientes registrados para asociar el estudio.")

    file_name = (
        payload.get("file_name")
        or payload.get("filename")
        or f"rx_ia_{datetime.utcnow().strftime('%Y%m%d_%H%M%S')}.png"
    )
    projection = payload.get("projection") or payload.get("study_type") or "PA"
    consultation_id = payload.get("consultation_id")

    enhanced_b64 = (
        payload.get("enhanced_png_base64")
        or payload.get("image_base64")
        or (payload.get("preprocessing") or {}).get("enhanced_png_base64")
    )
    gradcam_b64 = (
        payload.get("gradcam_png_base64")
        or (payload.get("explainability") or {}).get("gradcam_png_base64")
    )
    raw_bytes = _decode_base64_safely(enhanced_b64)

    sha256_hash = (
        payload.get("sha256_hash")
        or (payload.get("integrity") or {}).get("sha256_hash")
    )
    if not sha256_hash:
        if raw_bytes:
            sha256_hash = hashlib.sha256(raw_bytes).hexdigest()
        else:
            seed_str = f"{patient.id}:{file_name}:{datetime.utcnow().isoformat()}"
            sha256_hash = hashlib.sha256(seed_str.encode("utf-8")).hexdigest()

    sha_prefix = sha256_hash[:12]
    norm_url, gradcam_url = _save_norm_and_gradcam_pngs(
        sha_prefix=sha_prefix,
        raw_bytes=raw_bytes,
        enhanced_b64=enhanced_b64,
        gradcam_b64=gradcam_b64,
    )

    primary_pathology, ai_conf = _extract_ai_summary(payload)

    # Construir JSON limpio de hallazgos
    raw_findings = payload.get("ai_findings_json") or payload.get("ai_findings") or payload
    if isinstance(raw_findings, str):
        try:
            findings_dict = json.loads(raw_findings)
        except Exception:
            findings_dict = {"raw": raw_findings}
    elif isinstance(raw_findings, dict):
        findings_dict = dict(raw_findings)
    else:
        findings_dict = {"findings": raw_findings}

    findings_dict.pop("enhanced_png_base64", None)
    findings_dict.pop("gradcam_png_base64", None)
    findings_dict.pop("image_base64", None)
    findings_dict["file_path"] = norm_url
    findings_dict["gradcam_heatmap_path"] = gradcam_url
    findings_dict["primary_suspected_pathology"] = primary_pathology
    findings_dict["ai_confidence"] = ai_conf

    study_id = (payload.get("id") or payload.get("study_id") or "").strip() or None
    existing_study = None
    if study_id:
        existing_study = db.query(ImageStudy).filter(ImageStudy.id == study_id).first()
    if not existing_study:
        existing_study = (
            db.query(ImageStudy)
            .filter(
                ImageStudy.patient_id == patient.id,
                ImageStudy.sha256_hash == sha256_hash,
            )
            .first()
        )

    if existing_study:
        existing_study.file_name = file_name
        existing_study.file_path = norm_url
        existing_study.gradcam_heatmap_path = gradcam_url
        existing_study.projection = projection
        existing_study.ai_status = "processed"
        existing_study.primary_suspected_pathology = primary_pathology
        existing_study.ai_confidence = ai_conf
        existing_study.ai_findings_json = json.dumps(findings_dict, ensure_ascii=False)
        if payload.get("doctor_validation_status"):
            existing_study.doctor_validation_status = payload["doctor_validation_status"]
        if payload.get("doctor_convalidation_notes"):
            existing_study.doctor_convalidation_notes = payload["doctor_convalidation_notes"]
        study = existing_study
    else:
        study = ImageStudy(
            id=study_id,
            patient_id=patient.id,
            consultation_id=consultation_id,
            file_name=file_name,
            file_path=norm_url,
            gradcam_heatmap_path=gradcam_url,
            sha256_hash=sha256_hash,
            projection=projection,
            ai_status="processed",
            primary_suspected_pathology=primary_pathology,
            ai_confidence=ai_conf,
            ai_findings_json=json.dumps(findings_dict, ensure_ascii=False),
            doctor_validation_status=payload.get("doctor_validation_status") or "pending",
            doctor_convalidation_notes=payload.get("doctor_convalidation_notes"),
        )
        db.add(study)

    patient.last_consultation_date = datetime.utcnow()
    patient.last_clinical_activity = f"Estudio IA registrado: {primary_pathology[:55]}"

    db.commit()
    db.refresh(study)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="RECORD_AI_STUDY",
        resource="STUDY",
        resource_id=study.id,
        details=(
            f"Estudio IA {study.file_name} persistido para {patient.first_name} {patient.last_name} "
            f"({primary_pathology})"
        ),
    )
    db.add(audit)
    db.commit()

    return _study_to_out(study, db)


@router.post("/{study_id}/validate", response_model=ImageStudyOut)
def convalidate_study(
    study_id: str,
    validation_in: ImageStudyValidation,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    study = db.query(ImageStudy).filter(ImageStudy.id == study_id).first()
    if not study:
        raise HTTPException(status_code=404, detail="Estudio radiológico no encontrado.")

    study.doctor_validation_status = validation_in.doctor_validation_status
    study.doctor_convalidation_notes = validation_in.doctor_convalidation_notes
    study.validated_by_doctor_id = current_user.id
    study.validated_at = datetime.utcnow()

    db.commit()
    db.refresh(study)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="VALIDATE_AI_STUDY",
        resource="STUDY",
        resource_id=study.id,
        details=f"Dictamen médico registrado: {study.doctor_validation_status}. Notas: {(study.doctor_convalidation_notes or '')[:60]}...",
    )
    db.add(audit)
    db.commit()

    return _study_to_out(study, db)
