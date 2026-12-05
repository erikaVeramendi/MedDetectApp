from typing import Any, Dict, List, Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from ....db.session import get_db
from ....models.notification import AppNotification
from ....models.user import User
from ....models.audit import AuditLog
from .auth import get_current_user, resolve_linked_patient_id

router = APIRouter()


def _serialize_notification(n: AppNotification) -> Dict[str, Any]:
    return {
        "id": n.id,
        "recipient_role": n.recipient_role,
        "patient_id": n.patient_id,
        "user_id": n.user_id,
        "title": n.title,
        "message": n.message,
        "category": n.category,
        "target_route": n.target_route,
        "is_read": n.is_read,
        "created_at": n.created_at.isoformat() if n.created_at else None,
    }


@router.get("")
def get_notifications(
    unread_only: bool = Query(False),
    patient_id: Optional[str] = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> List[Dict[str, Any]]:
    q = db.query(AppNotification)
    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        q = q.filter(
            (AppNotification.recipient_role == "patient")
            & ((AppNotification.patient_id == own_pid) | (AppNotification.patient_id.is_(None)))
        )
    else:
        q = q.filter(AppNotification.recipient_role.in_([current_user.role, "doctor", "all"]))
        if patient_id:
            q = q.filter(AppNotification.patient_id == patient_id)

    if unread_only:
        q = q.filter(AppNotification.is_read == False)  # noqa: E712

    rows = q.order_by(AppNotification.created_at.desc()).limit(50).all()
    return [_serialize_notification(n) for n in rows]


@router.put("/read-all")
def mark_all_notifications_read(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    q = db.query(AppNotification).filter(AppNotification.is_read == False)  # noqa: E712
    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        q = q.filter(
            (AppNotification.recipient_role == "patient")
            & ((AppNotification.patient_id == own_pid) | (AppNotification.patient_id.is_(None)))
        )
    else:
        q = q.filter(AppNotification.recipient_role.in_([current_user.role, "doctor", "all"]))

    updated = 0
    for row in q.all():
        row.is_read = True
        updated += 1
    db.commit()

    db.add(
        AuditLog(
            user_id=current_user.id,
            user_email=current_user.email,
            user_role=current_user.role,
            action="MARK_ALL_NOTIFICATIONS_READ",
            resource="NOTIFICATION",
            details=f"{updated} notificación(es) marcadas como leídas.",
        )
    )
    db.commit()
    return {"status": "ok", "updated_count": updated}


@router.put("/{notification_id}/read")
def mark_notification_read(
    notification_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Dict[str, Any]:
    notif = db.query(AppNotification).filter(AppNotification.id == notification_id).first()
    if not notif:
        raise HTTPException(status_code=404, detail="Notificación no encontrada.")

    if current_user.role == "patient":
        own_pid = resolve_linked_patient_id(db, current_user)
        if notif.patient_id and notif.patient_id != own_pid:
            raise HTTPException(status_code=403, detail="No autorizado.")

    notif.is_read = True
    db.commit()
    db.refresh(notif)
    return _serialize_notification(notif)
