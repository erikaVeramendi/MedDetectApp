from fastapi import APIRouter
from .endpoints import (
    auth,
    patients,
    consultations,
    studies,
    admin,
    lab_orders,
    portal,
    appointments,
    notifications,
    catalog,
)

api_router = APIRouter()

api_router.include_router(auth.router, prefix="/auth", tags=["Autenticación & Sesión"])
api_router.include_router(patients.router, prefix="/patients", tags=["Pacientes"])
api_router.include_router(consultations.router, prefix="/consultations", tags=["Consultas Médicas"])
api_router.include_router(appointments.router, prefix="/appointments", tags=["Citas & Agenda"])
api_router.include_router(notifications.router, prefix="/notifications", tags=["Notificaciones"])
api_router.include_router(catalog.router, prefix="/catalog", tags=["Catálogos & Educación"])
api_router.include_router(studies.router, prefix="/studies", tags=["Estudios de Imagen"])
api_router.include_router(lab_orders.router, prefix="/lab-orders", tags=["Órdenes de Laboratorio"])
api_router.include_router(admin.router, prefix="/admin", tags=["Administración & Auditoría"])
api_router.include_router(portal.router, prefix="/portal", tags=["Portal del Paciente"])
