import json
from datetime import datetime
from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from ....db.session import get_db
from ....models.lab_order import LabOrder, LabIncident
from ....models.user import User
from ....models.audit import AuditLog
from ....schemas.lab_order import (
    LabOrderCreate,
    LabOrderUpdate,
    LabOrderOut,
    LabIncidentCreate,
    LabIncidentResolve,
    LabIncidentOut,
)
from .auth import get_current_user

router = APIRouter()


def _order_to_out(order: LabOrder) -> LabOrderOut:
    try:
        parameters = json.loads(order.parameters_json or "[]")
    except Exception:
        parameters = []
    try:
        documents = json.loads(order.documents_json or "[]")
    except Exception:
        documents = []
    try:
        checklist = json.loads(order.checklist_json or "{}")
    except Exception:
        checklist = {}
    try:
        versions = json.loads(order.versions_json or "[]")
    except Exception:
        versions = []
    try:
        status_timeline = json.loads(order.status_timeline_json or "[]")
    except Exception:
        status_timeline = []

    return LabOrderOut(
        id=order.id,
        request_code=order.request_code,
        patient_id=order.patient_id,
        patient_name=order.patient_name,
        patient_clinical_id=order.patient_clinical_id,
        study_name=order.study_name,
        test_category=order.test_category,
        requesting_doctor=order.requesting_doctor,
        source=order.source,
        external_lab_name=order.external_lab_name,
        request_date=order.request_date,
        sample_date=order.sample_date,
        processed_date=order.processed_date,
        priority=order.priority,
        status=order.status,
        clinical_indications=order.clinical_indications,
        parameters=parameters,
        documents=documents,
        checklist=checklist,
        versions=versions,
        status_timeline=status_timeline,
        validated_by=order.validated_by,
        validated_at=order.validated_at,
        registered_by=order.registered_by,
        has_incident=order.has_incident,
        incident_summary=order.incident_summary,
        created_at=order.created_at,
        updated_at=order.updated_at,
    )


@router.get("", response_model=List[LabOrderOut])
def get_lab_orders(
    patient_id: Optional[str] = Query(None),
    status: Optional[str] = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    q = db.query(LabOrder)
    if patient_id:
        q = q.filter(LabOrder.patient_id == patient_id)
    if status:
        q = q.filter(LabOrder.status == status)
    orders = q.order_by(LabOrder.request_date.desc()).all()
    return [_order_to_out(o) for o in orders]


@router.post("", response_model=LabOrderOut)
def create_lab_order(
    order_in: LabOrderCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    order = LabOrder(
        id=order_in.id if order_in.id else None,
        request_code=order_in.request_code,
        patient_id=order_in.patient_id,
        patient_name=order_in.patient_name,
        patient_clinical_id=order_in.patient_clinical_id,
        study_name=order_in.study_name,
        test_category=order_in.test_category,
        requesting_doctor=order_in.requesting_doctor,
        source=order_in.source,
        external_lab_name=order_in.external_lab_name,
        request_date=order_in.request_date or datetime.utcnow(),
        priority=order_in.priority,
        status=order_in.status,
        clinical_indications=order_in.clinical_indications,
        parameters_json=json.dumps(order_in.parameters),
        documents_json=json.dumps(order_in.documents),
        checklist_json=json.dumps(order_in.checklist),
        versions_json=json.dumps(order_in.versions),
        status_timeline_json=json.dumps(order_in.status_timeline),
        registered_by=order_in.registered_by,
    )
    db.add(order)
    db.commit()
    db.refresh(order)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="CREATE_LAB_ORDER",
        resource="LAB_ORDER",
        resource_id=order.id,
        details=f"Orden de laboratorio {order.request_code} ({order.study_name}) creada para {order.patient_name}",
    )
    db.add(audit)
    db.commit()

    return _order_to_out(order)


@router.put("/{order_id}", response_model=LabOrderOut)
def update_lab_order(
    order_id: str,
    order_in: LabOrderUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    order = (
        db.query(LabOrder)
        .filter((LabOrder.id == order_id) | (LabOrder.request_code == order_id))
        .first()
    )
    if not order:
        raise HTTPException(status_code=404, detail="Orden de laboratorio no encontrada.")

    if order_in.status is not None:
        order.status = order_in.status
    if order_in.sample_date is not None:
        order.sample_date = order_in.sample_date
    if order_in.processed_date is not None:
        order.processed_date = order_in.processed_date
    if order_in.parameters is not None:
        order.parameters_json = json.dumps(order_in.parameters)
    if order_in.documents is not None:
        order.documents_json = json.dumps(order_in.documents)
    if order_in.checklist is not None:
        order.checklist_json = json.dumps(order_in.checklist)
    if order_in.versions is not None:
        order.versions_json = json.dumps(order_in.versions)
    if order_in.status_timeline is not None:
        order.status_timeline_json = json.dumps(order_in.status_timeline)
    if order_in.validated_by is not None:
        order.validated_by = order_in.validated_by
    if order_in.validated_at is not None:
        order.validated_at = order_in.validated_at
    if order_in.registered_by is not None:
        order.registered_by = order_in.registered_by
    if order_in.has_incident is not None:
        order.has_incident = order_in.has_incident
    if order_in.incident_summary is not None:
        order.incident_summary = order_in.incident_summary

    order.updated_at = datetime.utcnow()
    db.commit()
    db.refresh(order)

    audit = AuditLog(
        user_id=current_user.id,
        user_email=current_user.email,
        user_role=current_user.role,
        action="UPDATE_LAB_ORDER",
        resource="LAB_ORDER",
        resource_id=order.id,
        details=f"Orden {order.request_code} actualizada a estado '{order.status}'",
    )
    db.add(audit)
    db.commit()

    return _order_to_out(order)


@router.get("/incidents", response_model=List[LabIncidentOut])
def get_lab_incidents(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    return db.query(LabIncident).order_by(LabIncident.created_at.desc()).all()


@router.post("/incidents", response_model=LabIncidentOut)
def create_lab_incident(
    inc_in: LabIncidentCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    inc = LabIncident(**inc_in.model_dump(exclude_none=True))
    db.add(inc)
    order = db.query(LabOrder).filter(LabOrder.request_code == inc_in.study_code).first()
    if order:
        order.has_incident = True
        order.incident_summary = inc_in.title
    db.commit()
    db.refresh(inc)
    return inc


@router.put("/incidents/{incident_id}/resolve", response_model=LabIncidentOut)
def resolve_lab_incident(
    incident_id: str,
    res_in: LabIncidentResolve,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    inc = db.query(LabIncident).filter(LabIncident.id == incident_id).first()
    if not inc:
        raise HTTPException(status_code=404, detail="Incidencia no encontrada.")
    inc.status = res_in.status
    inc.resolution_notes = res_in.resolution_notes
    inc.resolved_at = datetime.utcnow()
    db.commit()
    db.refresh(inc)
    return inc

