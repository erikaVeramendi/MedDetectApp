import base64
from typing import Optional
from fastapi import APIRouter, UploadFile, File, Form, Response, HTTPException
from pydantic import BaseModel
from ..models.vision_inferencer import VisionInferencer
from ..utils.bolivian_xray_pipeline import BolivianXRayPipeline
from ..utils.gradcam import compute_real_gradcam

router = APIRouter()
inferencer = VisionInferencer()


class AnalyzeStudyRequest(BaseModel):
    filename: str = "rx_torax_bolivia.png"
    study_type: str = "Radiografía de Tórax PA"
    clinical_context: str = ""
    selected_pathology_key: str = ""
    image_base64: Optional[str] = None


@router.get("/catalog-12")
async def get_12_pathologies_catalog():
    """Devuelve las 12 patologías respiratorias abordadas y métricas de adaptación boliviana."""
    return inferencer.get_catalog_and_training_summary()


@router.post("/analyze")
async def analyze_study_json(payload: AnalyzeStudyRequest):
    """
    Endpoint principal para convertir DICOM/JPEG/PNG -> PNG Estándar + CLAHE 8x8 Boliviano,
    ejecutar el clasificador radiómico de 12 patologías y devolver Diagnóstico Detallado + Grad-CAM real.
    """
    raw_bytes = b""
    if payload.image_base64:
        b64_str = payload.image_base64.split(",")[-1]
        try:
            raw_bytes = base64.b64decode(b64_str)
        except Exception:
            raw_bytes = b""

    try:
        return inferencer.predict(
            image_bytes=raw_bytes,
            filename=payload.filename,
            study_type=payload.study_type,
            clinical_context=payload.clinical_context,
            selected_pathology_key=payload.selected_pathology_key,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@router.post("/predict")
async def predict_xray(
    file: Optional[UploadFile] = File(default=None),
    filename: str = Form(default="rx_torax_bolivia.png"),
    study_type: str = Form(default="Radiografía de Tórax PA"),
    clinical_context: str = Form(default=""),
    selected_pathology_key: str = Form(default=""),
):
    content = b""
    actual_filename = filename
    if file is not None:
        content = await file.read()
        if file.filename:
            actual_filename = file.filename

    try:
        return inferencer.predict(
            image_bytes=content,
            filename=actual_filename,
            study_type=study_type,
            clinical_context=clinical_context,
            selected_pathology_key=selected_pathology_key,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@router.post("/gradcam")
async def get_gradcam_heatmap(file: UploadFile = File(...)):
    content = await file.read()
    try:
        pred = inferencer.predict(
            image_bytes=content,
            filename=file.filename or "study.png",
        )
        b64_png = pred["image_conversion"]["gradcam_png_base64"].split(",")[-1]
        return Response(content=base64.b64decode(b64_png), media_type="image/png")
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
