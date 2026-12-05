import uuid
from datetime import datetime
from sqlalchemy import Column, String, Boolean, DateTime, Text
from ..db.base import Base


class AppNotification(Base):
    __tablename__ = "app_notifications"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    recipient_role = Column(String(50), default="patient", nullable=False, index=True)  # patient | doctor | all
    patient_id = Column(String(36), nullable=True, index=True)
    user_id = Column(String(36), nullable=True, index=True)
    title = Column(String(255), nullable=False)
    message = Column(Text, nullable=False)
    category = Column(String(60), default="general", nullable=False)  # report | appointment | tracking | alert | security
    target_route = Column(String(150), nullable=True)
    is_read = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False, index=True)
