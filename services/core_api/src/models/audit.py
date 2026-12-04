import uuid
from datetime import datetime
from sqlalchemy import Column, String, DateTime, Text
from ..db.base import Base

class AuditLog(Base):
    __tablename__ = "audit_logs"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String(36), nullable=True)
    user_email = Column(String(255), nullable=True)
    user_role = Column(String(50), nullable=True)

    action = Column(String(100), nullable=False) # e.g., "LOGIN", "VIEW_PATIENT", "VALIDATE_AI"
    resource = Column(String(100), nullable=False) # e.g., "PATIENT", "STUDY", "USER"
    resource_id = Column(String(100), nullable=True)
    details = Column(Text, nullable=True)
    ip_address = Column(String(50), nullable=True)

    created_at = Column(DateTime, default=datetime.utcnow, index=True)
