import hashlib
import json
import logging
import math
import os
import struct
import zlib
from datetime import date, datetime, timedelta
from typing import Dict, Tuple
from sqlalchemy.orm import Session

from ..core.security import get_password_hash
from ..models.user import User
from ..models.patient import Patient
from ..models.consultation import Consultation
from ..models.study import ImageStudy
from ..models.lab_order import LabOrder, LabIncident
from ..models.audit import AuditLog
from ..models.portal import PatientSymptomLog, PatientDocument
from ..models.appointment import Appointment
from ..models.notification import AppNotification

logger = logging.getLogger("meddetect.init_db")


def _generate_radiograph_and_gradcam_pair(
    norm_path: str,
    gradcam_path: str,
    hotspot_xy: Tuple[float, float],
    hotspot_sigma: float,
    hotspot_intensity: float,
    label_text: str,
    secondary_xy: Tuple[float, float] = (0.35, 0.55),
    secondary_intensity: float = 0.25,
) -> str:
    """
    Genera en disco un par real de imágenes PNG (Radiografía Normalizada CLAHE + Mapa de Calor Grad-CAM)
    usando NumPy y Pillow si aún no existen, y retorna el hash SHA-256 real del archivo normalizado.
    """
    os.makedirs(os.path.dirname(norm_path), exist_ok=True)

    if not (os.path.exists(norm_path) and os.path.exists(gradcam_path)):
        try:
            import numpy as np
            from PIL import Image, ImageDraw

            size = 512
            y_grid, x_grid = np.mgrid[0:size, 0:size].astype(np.float32) / float(size)

            # Fondo anatómico de caja torácica
            thorax = np.exp(-(((x_grid - 0.5) / 0.42) ** 2 + ((y_grid - 0.52) / 0.44) ** 2))
            base_img = 35.0 + 155.0 * thorax

            # Campos pulmonares radiolúcidos (derecho del paciente = izquierda de la imagen PA)
            right_lung = np.exp(-(((x_grid - 0.33) / 0.14) ** 2 + ((y_grid - 0.48) / 0.27) ** 2))
            left_lung = np.exp(-(((x_grid - 0.67) / 0.13) ** 2 + ((y_grid - 0.49) / 0.26) ** 2))
            base_img -= 115.0 * np.clip(right_lung + left_lung, 0.0, 1.0)

            # Silueta mediastínica / columna y corazón
            spine = np.exp(-(((x_grid - 0.50) / 0.045) ** 2 + ((y_grid - 0.50) / 0.45) ** 2))
            heart = np.exp(-(((x_grid - 0.57) / 0.11) ** 2 + ((y_grid - 0.60) / 0.14) ** 2))
            base_img += 85.0 * spine + 70.0 * heart

            # Arcos costales simulados
            rib_pattern = np.sin((y_grid * 42.0) + ((x_grid - 0.5) ** 2) * 14.0)
            rib_mask = np.clip(right_lung + left_lung, 0.0, 1.0)
            base_img += 14.0 * rib_pattern * rib_mask

            # Cúpulas diafragmáticas inferiores
            diaphragm = np.exp(-(((y_grid - 0.84) / 0.08) ** 2)) * thorax
            base_img += 65.0 * diaphragm

            # Opacidad patológica principal (foco de consolidación / atelectasia)
            hx, hy = hotspot_xy
            lesion_main = np.exp(-(((x_grid - hx) / hotspot_sigma) ** 2 + ((y_grid - hy) / hotspot_sigma) ** 2))
            sx, sy = secondary_xy
            lesion_sec = np.exp(-(((x_grid - sx) / (hotspot_sigma * 1.15)) ** 2 + ((y_grid - sy) / (hotspot_sigma * 1.15)) ** 2))

            base_img += (95.0 * hotspot_intensity * lesion_main) + (45.0 * secondary_intensity * lesion_sec)

            # Ruido cuántico radiográfico determinista según el nombre del archivo
            seed_val = int(hashlib.md5(norm_path.encode("utf-8")).hexdigest()[:8], 16)
            rng = np.random.default_rng(seed_val)
            base_img += rng.normal(0.0, 3.2, size=(size, size))

            norm_uint8 = np.clip(base_img, 8, 248).astype(np.uint8)
            norm_pil = Image.fromarray(norm_uint8, mode="L").convert("RGB")
            draw_norm = ImageDraw.Draw(norm_pil)
            draw_norm.rectangle([(8, 8), (504, 32)], fill=(18, 24, 34))
            draw_norm.text((16, 14), label_text, fill=(210, 230, 245))
            norm_pil.save(norm_path, format="PNG")

            # Construcción de mapa de activación Grad-CAM (superposición térmica Jet/Turbo)
            act = np.clip(
                hotspot_intensity * lesion_main + secondary_intensity * lesion_sec,
                0.0,
                1.0,
            )
            # Colormap tipo Jet vectorizado
            r_heat = np.clip(1.5 - np.abs(4.0 * act - 3.0), 0.0, 1.0)
            g_heat = np.clip(1.5 - np.abs(4.0 * act - 2.0), 0.0, 1.0)
            b_heat = np.clip(1.5 - np.abs(4.0 * act - 1.0), 0.0, 1.0)

            gray_norm = norm_uint8.astype(np.float32) / 255.0
            alpha = np.clip(act * 0.72, 0.08, 0.72) * np.clip(thorax * 1.2, 0.0, 1.0)

            out_r = ((1.0 - alpha) * gray_norm + alpha * r_heat) * 255.0
            out_g = ((1.0 - alpha) * gray_norm + alpha * g_heat) * 255.0
            out_b = ((1.0 - alpha) * gray_norm + alpha * b_heat) * 255.0

            gradcam_rgb = np.stack([out_r, out_g, out_b], axis=-1).clip(0, 255).astype(np.uint8)
            gradcam_pil = Image.fromarray(gradcam_rgb, mode="RGB")
            draw_cam = ImageDraw.Draw(gradcam_pil)
            draw_cam.rectangle([(8, 8), (504, 32)], fill=(18, 24, 34))
            draw_cam.text((16, 14), f"GRAD-CAM | {label_text}", fill=(255, 210, 120))

            # Recuadro ROI sobre el foco principal
            cx, cy = int(hx * size), int(hy * size)
            rad = int(hotspot_sigma * size * 1.15)
            draw_cam.rectangle(
                [(max(12, cx - rad), max(40, cy - rad)), (min(500, cx + rad), min(500, cy + rad))],
                outline=(255, 90, 70),
                width=2,
            )
            gradcam_pil.save(gradcam_path, format="PNG")
        except Exception as img_exc:
            logger.warning(f"Usando generador PNG stdlib para ({norm_path}): {img_exc}")
            _write_stdlib_radiograph_and_gradcam(
                norm_path=norm_path,
                gradcam_path=gradcam_path,
                hotspot_xy=hotspot_xy,
                hotspot_sigma=hotspot_sigma,
                hotspot_intensity=hotspot_intensity,
            )

    with open(norm_path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def _encode_rgb_png(width: int, height: int, rgb_bytes: bytes) -> bytes:
    def _chunk(ctype: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(ctype + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", crc)

    row_span = width * 3
    scanlines = bytearray()
    for y in range(height):
        scanlines.append(0)
        start = y * row_span
        scanlines.extend(rgb_bytes[start : start + row_span])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _chunk(b"IHDR", ihdr)
        + _chunk(b"IDAT", zlib.compress(bytes(scanlines), 6))
        + _chunk(b"IEND", b"")
    )


def _write_stdlib_radiograph_and_gradcam(
    norm_path: str,
    gradcam_path: str,
    hotspot_xy: Tuple[float, float],
    hotspot_sigma: float,
    hotspot_intensity: float,
) -> None:
    size = 256
    hx, hy = hotspot_xy
    norm_buf = bytearray(size * size * 3)
    cam_buf = bytearray(size * size * 3)
    idx = 0
    inv_sigma2 = 1.0 / max(hotspot_sigma * hotspot_sigma, 0.002)

    for y in range(size):
        ny = y / float(size)
        for x in range(size):
            nx = x / float(size)
            thorax = math.exp(-(((nx - 0.5) / 0.42) ** 2 + ((ny - 0.52) / 0.44) ** 2))
            rlung = math.exp(-(((nx - 0.33) / 0.14) ** 2 + ((ny - 0.48) / 0.27) ** 2))
            llung = math.exp(-(((nx - 0.67) / 0.13) ** 2 + ((ny - 0.49) / 0.26) ** 2))
            lesion = math.exp(-(((nx - hx) ** 2 + (ny - hy) ** 2) * inv_sigma2))
            val = 35.0 + 150.0 * thorax - 105.0 * min(1.0, rlung + llung) + 90.0 * hotspot_intensity * lesion
            g = max(10, min(245, int(val)))
            norm_buf[idx] = g
            norm_buf[idx + 1] = g
            norm_buf[idx + 2] = g

            act = max(0.0, min(1.0, hotspot_intensity * lesion))
            rh = max(0.0, min(1.0, 1.5 - abs(4.0 * act - 3.0)))
            gh = max(0.0, min(1.0, 1.5 - abs(4.0 * act - 2.0)))
            bh = max(0.0, min(1.0, 1.5 - abs(4.0 * act - 1.0)))
            alpha = min(0.7, max(0.08, act * 0.7))
            gn = g / 255.0
            cam_buf[idx] = max(0, min(255, int(((1.0 - alpha) * gn + alpha * rh) * 255.0)))
            cam_buf[idx + 1] = max(0, min(255, int(((1.0 - alpha) * gn + alpha * gh) * 255.0)))
            cam_buf[idx + 2] = max(0, min(255, int(((1.0 - alpha) * gn + alpha * bh) * 255.0)))
            idx += 3

    with open(norm_path, "wb") as f:
        f.write(_encode_rgb_png(size, size, bytes(norm_buf)))
    with open(gradcam_path, "wb") as f:
        f.write(_encode_rgb_png(size, size, bytes(cam_buf)))


def ensure_seed_radiograph_files() -> Dict[str, str]:
    """
    Garantiza que las radiografías y mapas Grad-CAM semilla existan en ./storage/radiographs/
    y devuelve un diccionario {study_id: sha256_hash}.
    """
    radio_dir = os.path.join(".", "storage", "radiographs")
    os.makedirs(radio_dir, exist_ok=True)

    hashes: Dict[str, str] = {}
    hashes["std_rx_001"] = _generate_radiograph_and_gradcam_pair(
        norm_path=os.path.join(radio_dir, "std_rx_001_norm.png"),
        gradcam_path=os.path.join(radio_dir, "std_rx_001_gradcam.png"),
        hotspot_xy=(0.32, 0.63),
        hotspot_sigma=0.11,
        hotspot_intensity=0.92,
        label_text="HC-2026-0089 | ROSA E. FUENTES | RX PA DIA 1 (BASAL DER.)",
        secondary_xy=(0.35, 0.49),
        secondary_intensity=0.42,
    )
    hashes["std_rx_002"] = _generate_radiograph_and_gradcam_pair(
        norm_path=os.path.join(radio_dir, "std_rx_002_norm.png"),
        gradcam_path=os.path.join(radio_dir, "std_rx_002_gradcam.png"),
        hotspot_xy=(0.33, 0.64),
        hotspot_sigma=0.08,
        hotspot_intensity=0.28,
        label_text="HC-2026-0089 | ROSA E. FUENTES | RX PA DIA 14 (CONTROL)",
        secondary_xy=(0.66, 0.55),
        secondary_intensity=0.14,
    )
    hashes["std_rx_003"] = _generate_radiograph_and_gradcam_pair(
        norm_path=os.path.join(radio_dir, "std_rx_003_norm.png"),
        gradcam_path=os.path.join(radio_dir, "std_rx_003_gradcam.png"),
        hotspot_xy=(0.68, 0.65),
        hotspot_sigma=0.10,
        hotspot_intensity=0.87,
        label_text="HC-2026-0145 | MARIANA SEPULVEDA | RX AP URGENCIA",
        secondary_xy=(0.63, 0.48),
        secondary_intensity=0.45,
    )
    return hashes


def write_clinical_pdf_file(file_path: str, title: str, patient_name: str, summary_lines: list[str]) -> int:
    """
    Genera un documento PDF clínico válido (estándar PDF 1.4) en disco si no existe
    y retorna su tamaño real en bytes.
    """
    os.makedirs(os.path.dirname(file_path), exist_ok=True)
    if not os.path.exists(file_path):
        safe_title = title.replace("(", "[").replace(")", "]")
        safe_patient = patient_name.replace("(", "[").replace(")", "]")
        text_ops = [
            "BT",
            "/F1 14 Tf",
            "50 750 Td",
            f"(MedDetect - {safe_title}) Tj",
            "/F1 11 Tf",
            "0 -24 Td",
            f"(Paciente: {safe_patient}) Tj",
            "0 -18 Td",
            f"(Fecha de emision: {datetime.utcnow().strftime('%Y-%m-%d %H:%M UTC')}) Tj",
        ]
        for line in summary_lines:
            clean_line = line.replace("(", "[").replace(")", "]")
            text_ops.append("0 -18 Td")
            text_ops.append(f"({clean_line}) Tj")
        text_ops.append("ET")
        stream_content = "\n".join(text_ops).encode("latin-1", errors="replace")

        pdf_bytes = (
            b"%PDF-1.4\n"
            b"1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n"
            b"2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n"
            b"3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] "
            b"/Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >> endobj\n"
            b"4 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n"
            + f"5 0 obj << /Length {len(stream_content)} >> stream\n".encode("ascii")
            + stream_content
            + b"\nendstream endobj\n"
            b"xref\n0 6\n0000000000 65535 f \n"
            b"trailer << /Size 6 /Root 1 0 R >>\nstartxref\n0\n%%EOF\n"
        )
        with open(file_path, "wb") as f:
            f.write(pdf_bytes)

    return os.path.getsize(file_path)


def seed_initial_data(db: Session) -> None:
    """
    Inicializa los datos semilla en PostgreSQL únicamente cuando la base de datos es nueva.
    Si ya existen usuarios o registros de auditoría, NO re-inserta pacientes, consultas u
    órdenes de laboratorio que hayan sido eliminados por el usuario.
    """
    try:
        # Asegurar siempre que los archivos PNG base y directorios de medios existan en disco
        os.makedirs(os.path.join(".", "storage", "radiographs"), exist_ok=True)
        os.makedirs(os.path.join(".", "storage", "documents"), exist_ok=True)
        study_hashes = ensure_seed_radiograph_files()

        existing_user_count = db.query(User).count()
        existing_audit_count = db.query(AuditLog).count()
        is_brand_new_db = existing_user_count == 0 and existing_audit_count == 0

        # 1. Semilla de Usuarios para los 4 portales (solo si la BD es nueva)
        if existing_user_count == 0:
            demo_users = [
                {
                    "id": "usr_doc_001",
                    "email": "dra.valenzuela@meddetect.org",
                    "password": "doctor123",
                    "full_name": "Dra. Camila Valenzuela",
                    "role": "doctor",
                    "institution": "Hospital Clínico Central / Lab Resp-IA",
                    "medical_license": "MED-78421-CH",
                },
                {
                    "id": "usr_adm_002",
                    "email": "admin.director@meddetect.org",
                    "password": "admin123",
                    "full_name": "Dr. Roberto Mendoza (Admin)",
                    "role": "admin",
                    "institution": "Dirección Médica e Informática Clínica",
                    "medical_license": "ADM-0012",
                },
                {
                    "id": "usr_lab_003",
                    "email": "tm.gonzalez@meddetect.org",
                    "password": "lab123",
                    "full_name": "Tec. Manuel González (Laboratorio)",
                    "role": "laboratory",
                    "institution": "Laboratorio Clínico & Bioquímica Central",
                    "medical_license": "LAB-44120-CH",
                },
                {
                    "id": "usr_lab_004",
                    "email": "dr.soto@meddetect.org",
                    "password": "radio123",
                    "full_name": "Dr. Alejandro Soto (Laboratorio / Imagenología)",
                    "role": "laboratory",
                    "institution": "Laboratorio Clínico & Imagenología Torácica",
                    "medical_license": "LAB-99210-CH",
                },
                {
                    "id": "usr_pat_001",
                    "email": "paciente.carlos@meddetect.org",
                    "password": "paciente123",
                    "full_name": "Carlos Morales Vega",
                    "role": "patient",
                    "institution": "Hospital Clínico Central / Programa Respiratorio",
                    "medical_license": None,
                },
            ]

            for u_data in demo_users:
                exists = db.query(User).filter(User.email == u_data["email"]).first()
                if not exists:
                    user = User(
                        id=u_data["id"],
                        email=u_data["email"],
                        hashed_password=get_password_hash(u_data["password"]),
                        full_name=u_data["full_name"],
                        role=u_data["role"],
                        institution=u_data["institution"],
                        medical_license=u_data["medical_license"],
                        is_active=True,
                    )
                    db.add(user)
            db.commit()

        # 2. Semilla de Pacientes Clínicos (NUNCA re-insertar si ya hay usuarios o auditoría previa)
        if is_brand_new_db and db.query(Patient).count() == 0:
            now = datetime.utcnow()
            patients = [
                Patient(
                    id="pat_001",
                    medical_record_number="HC-2026-0089",
                    national_id="14.892.411-K",
                    first_name="Rosa Elena",
                    last_name="Fuentes Morales",
                    birth_date=date(1960, 4, 15),
                    gender="Femenino",
                    phone="+56 9 8765 4321",
                    email="rosa.fuentes@correo.cl",
                    address="Av. Providencia 1240, Depto 402, Santiago",
                    has_smoking_history=True,
                    has_copd=True,
                    has_hypertension=True,
                    occupational_exposure="Industria textil (polvo de fibra)",
                    allergy_notes="Penicilina",
                    status="in_treatment",
                    last_consultation_date=now - timedelta(hours=2),
                    last_clinical_activity="RX Tórax AP solicitada e inferencia IA en proceso",
                    tracking_status="Alerta respiratoria (SatO2 89%)",
                ),
                Patient(
                    id="pat_002",
                    medical_record_number="HC-2026-0120",
                    national_id="18.234.901-2",
                    first_name="Héctor",
                    last_name="Tapia Godoy",
                    birth_date=date(1985, 11, 23),
                    gender="Masculino",
                    phone="+56 9 7654 3210",
                    email="hector.tapia@correo.cl",
                    address="Calle Los Alerces 450, La Florida, Santiago",
                    has_asthma=True,
                    has_smoking_history=False,
                    allergy_notes="AINES (Aspirina)",
                    status="active",
                    last_consultation_date=now - timedelta(hours=5),
                    last_clinical_activity="Consulta de control por tos seca post-infecciosa",
                    tracking_status="En seguimiento activo",
                ),
                Patient(
                    id="pat_003",
                    medical_record_number="HC-2026-0145",
                    national_id="11.542.109-8",
                    first_name="Mariana",
                    last_name="Sepúlveda Castro",
                    birth_date=date(1955, 8, 9),
                    gender="Femenino",
                    phone="+56 9 6543 2109",
                    email="mariana.sepulveda@correo.cl",
                    address="Pasaje El Roble 22, Maipú, Santiago",
                    has_smoking_history=True,
                    has_diabetes=True,
                    has_hypertension=True,
                    occupational_exposure="Transporte de carga pesada",
                    status="in_treatment",
                    last_consultation_date=now - timedelta(days=1),
                    last_clinical_activity="Angio-TAC y Dímero D solicitados por sospecha TEP",
                    tracking_status="Alerta prioritaria (TEP)",
                ),
                Patient(
                    id="pat_004",
                    medical_record_number="HC-2026-0160",
                    national_id="16.789.012-3",
                    first_name="Carlos",
                    last_name="Morales Vega",
                    birth_date=date(1992, 3, 14),
                    gender="Masculino",
                    phone="+56 9 5432 1098",
                    email="carlos.morales@correo.cl",
                    address="Av. Las Condes 9800, Santiago",
                    has_asthma=True,
                    has_smoking_history=False,
                    status="active",
                    last_consultation_date=now - timedelta(days=3),
                    last_clinical_activity="Espirometría basal completada post-crisis asmática",
                    tracking_status="Estable compensado",
                ),
            ]
            db.add_all(patients)
            db.commit()

        # 3. Semilla de Consultas Médicas (solo si la BD es nueva)
        if is_brand_new_db and db.query(Consultation).count() == 0:
            now = datetime.utcnow()
            consultations = [
                Consultation(
                    id="cst_101",
                    patient_id="pat_001",
                    patient_name="Rosa Elena Fuentes",
                    doctor_id="usr_doc_001",
                    doctor_name="Dra. Camila Valenzuela",
                    status="in_progress",
                    chief_complaint="Tos productiva con desgarro mucopurulento y disnea progresiva de 5 días",
                    respiratory_symptoms=json.dumps([
                        {"code": "SYMP_01", "name": "Tos Productiva", "severity": "severe", "daysOfEvolution": 5},
                        {"code": "SYMP_02", "name": "Disnea de medianos esfuerzos", "severity": "moderate", "daysOfEvolution": 3},
                        {"code": "SYMP_03", "name": "Sensación Febril", "severity": "moderate", "daysOfEvolution": 2},
                    ]),
                    clinical_history_notes="Antecedente de EPOC y tabaquismo (IPA 15). Sin alergias medicamentosas conocidas.",
                    temperature=38.2,
                    oxygen_saturation=89,
                    heart_rate=98,
                    respiratory_rate=24,
                    physical_exam="Murmullo pulmonar disminuido globalmente con crepitaciones húmedas en base pulmonar derecha. Sin signos de tiraje intercostal.",
                    requires_xray=True,
                    study_id="std_rx_001",
                    clinical_impression="Sospecha de Neumonía Adquirida en la Comunidad (NAC) basal derecha en paciente con EPOC descompensada. Insuficiencia respiratoria parcial.",
                    treatment_plan="1. Cánula nasal de oxígeno a 2 L/min para titular SatO2 > 92%.\n2. RX Tórax urgente y analítica sanguínea.\n3. Amoxicilina + Ácido Clavulánico 875/125 mg c/12h VO.\n4. Salbutamol 2 puff c/6h en aerosol.",
                    is_confirmed_by_doctor=False,
                    created_at=now - timedelta(hours=2),
                ),
                Consultation(
                    id="cst_102",
                    patient_id="pat_002",
                    patient_name="Héctor Tapia Godoy",
                    doctor_id="usr_doc_001",
                    doctor_name="Dra. Camila Valenzuela",
                    status="draft",
                    chief_complaint="Control post-alta por bronquitis aguda y tos seca persistente",
                    respiratory_symptoms=json.dumps([
                        {"code": "SYMP_04", "name": "Tos seca irritativa", "severity": "mild", "daysOfEvolution": 12},
                    ]),
                    clinical_history_notes="Hipertensión arterial en tratamiento con Enalapril. No fumador.",
                    temperature=36.6,
                    oxygen_saturation=96,
                    heart_rate=72,
                    respiratory_rate=16,
                    physical_exam="Campos pulmonares bien ventilados, sin ruidos agregados ni sibilancias.",
                    requires_xray=False,
                    clinical_impression="Tos post-infecciosa subaguda en resolución. Auscultación normal.",
                    treatment_plan="1. Hidratación abundante.\n2. Suspensión de antibióticos.\n3. Control SOS si reaparece fiebre.",
                    is_confirmed_by_doctor=False,
                    created_at=now - timedelta(hours=5),
                ),
                Consultation(
                    id="cst_103",
                    patient_id="pat_003",
                    patient_name="Mariana Sepúlveda Castro",
                    doctor_id="usr_doc_001",
                    doctor_name="Dra. Camila Valenzuela",
                    status="pending_review",
                    chief_complaint="Disnea súbita y dolor pleurítico en hemitórax izquierdo",
                    respiratory_symptoms=json.dumps([
                        {"code": "SYMP_05", "name": "Dolor pleurítico", "severity": "severe", "daysOfEvolution": 1},
                        {"code": "SYMP_02", "name": "Disnea de reposo", "severity": "severe", "daysOfEvolution": 1},
                    ]),
                    clinical_history_notes="Uso de anticonceptivos orales combinados. Viaje prolongado en avión hace 3 días.",
                    temperature=37.1,
                    oxygen_saturation=91,
                    heart_rate=110,
                    respiratory_rate=26,
                    physical_exam="Taquicárdica, taquipneica. Hipofonesis en base izquierda. Score de Wells moderado-alto.",
                    requires_xray=True,
                    study_id="std_rx_003",
                    clinical_impression="Alta sospecha de Tromboembolismo Pulmonar (TEP). Requiere confirmación con Angio-TAC y Dímero D.",
                    treatment_plan="1. Traslado inmediato a Unidad de Cuidados Intermedios.\n2. Angio-TAC pulmonar de urgencia.\n3. Inicio de heparina de bajo peso molecular si no hay contraindicaciones.",
                    is_confirmed_by_doctor=False,
                    created_at=now - timedelta(days=1),
                ),
                Consultation(
                    id="cst_104",
                    patient_id="pat_004",
                    patient_name="Carlos Morales Vega",
                    doctor_id="usr_doc_001",
                    doctor_name="Dra. Camila Valenzuela",
                    status="finalized",
                    chief_complaint="Asma bronquial con exacerbación leve tras exposición a alérgenos ambientales",
                    respiratory_symptoms=json.dumps([
                        {"code": "SYMP_06", "name": "Sibilancias espiratorias", "severity": "moderate", "daysOfEvolution": 2},
                    ]),
                    clinical_history_notes="Asma alérgica desde la infancia. Tratamiento de mantención con Budesonida/Formoterol.",
                    temperature=36.8,
                    oxygen_saturation=97,
                    heart_rate=78,
                    respiratory_rate=18,
                    physical_exam="Sibilancias espiratorias bilaterales dispersas. Flujo espiratorio máximo (PEF) 75% del teórico.",
                    requires_xray=False,
                    clinical_impression="Crisis asmática leve compensada post aerosolterapia.",
                    treatment_plan="1. Mantener Budesonida/Formoterol 160/4.5 mcg 2 inhalaciones c/12h.\n2. Salbutamol de rescate según necesidad.\n3. Control con espirometría en 3 semanas.",
                    is_confirmed_by_doctor=True,
                    finalized_at=now - timedelta(days=3),
                    created_at=now - timedelta(days=3),
                ),
            ]
            db.add_all(consultations)
            db.commit()

        # 4. Semilla de Estudios Radiológicos Reales (std_rx_001, std_rx_002, std_rx_003)
        if db.query(ImageStudy).count() == 0:
            now = datetime.utcnow()
            pat_001_exists = db.query(Patient).filter(Patient.id == "pat_001").first() is not None
            pat_003_exists = db.query(Patient).filter(Patient.id == "pat_003").first() is not None
            cst_101_exists = db.query(Consultation).filter(Consultation.id == "cst_101").first() is not None
            cst_103_exists = db.query(Consultation).filter(Consultation.id == "cst_103").first() is not None

            seed_studies = []
            if pat_001_exists:
                seed_studies.append(
                    ImageStudy(
                        id="std_rx_001",
                        patient_id="pat_001",
                        consultation_id="cst_101" if cst_101_exists else None,
                        file_name="rx_torax_rosa_fuentes_dia1_basal.png",
                        file_path="/media/radiographs/std_rx_001_norm.png",
                        gradcam_heatmap_path="/media/radiographs/std_rx_001_gradcam.png",
                        sha256_hash=study_hashes["std_rx_001"],
                        projection="PA",
                        ai_status="processed",
                        primary_suspected_pathology="Neumonía Bacteriana (Consolidación basal derecha)",
                        ai_confidence=0.914,
                        ai_findings_json=json.dumps(
                            {
                                "study_id": "std_rx_001",
                                "primary_suspected_pathology": "Neumonía Bacteriana (Consolidación basal derecha)",
                                "ai_confidence": 0.914,
                                "findings": [
                                    {
                                        "pathology": "Consolidación Alveolar Basal Derecha (NAC)",
                                        "probability": 0.914,
                                        "severity": "Alta",
                                        "anatomical_zone": "Lóbulo inferior derecho (segmentos basales)",
                                    },
                                    {
                                        "pathology": "Infiltrado Intersticial Peribronquial",
                                        "probability": 0.682,
                                        "severity": "Moderada",
                                        "anatomical_zone": "Región paracardíaca derecha",
                                    },
                                    {
                                        "pathology": "Derrame Pleural Costofrénico",
                                        "probability": 0.245,
                                        "severity": "Leve",
                                        "anatomical_zone": "Seno costofrénico lateral derecho",
                                    },
                                ],
                                "roi_hotspot": {"x": 0.32, "y": 0.63, "peak_activation": 0.92},
                                "clinical_recommendation": "Correlacionar con fiebre, SatO2 y leucocitosis. Iniciar cobertura antibiótica betalactámica y control radiológico evolutivo en 14 días.",
                            },
                            ensure_ascii=False,
                        ),
                        doctor_validation_status="validated",
                        doctor_convalidation_notes="Se confirma consolidación alveolar en lóbulo inferior derecho con broncograma aéreo. Correlaciona con clínica febril y crepitaciones basales.",
                        validated_by_doctor_id="usr_doc_001",
                        validated_at=now - timedelta(days=13),
                        created_at=now - timedelta(days=14),
                    )
                )
                seed_studies.append(
                    ImageStudy(
                        id="std_rx_002",
                        patient_id="pat_001",
                        consultation_id="cst_101" if cst_101_exists else None,
                        file_name="rx_torax_rosa_fuentes_dia14_control.png",
                        file_path="/media/radiographs/std_rx_002_norm.png",
                        gradcam_heatmap_path="/media/radiographs/std_rx_002_gradcam.png",
                        sha256_hash=study_hashes["std_rx_002"],
                        projection="PA",
                        ai_status="processed",
                        primary_suspected_pathology="Resolución radiológica (>75% aclaramiento basal derecho)",
                        ai_confidence=0.886,
                        ai_findings_json=json.dumps(
                            {
                                "study_id": "std_rx_002",
                                "primary_suspected_pathology": "Resolución radiológica (>75% aclaramiento basal derecho)",
                                "ai_confidence": 0.886,
                                "findings": [
                                    {
                                        "pathology": "Aclaramiento parenquimatoso basal derecho post-tratamiento",
                                        "probability": 0.886,
                                        "severity": "Baja",
                                        "anatomical_zone": "Lóbulo inferior derecho",
                                    },
                                    {
                                        "pathology": "Engrosamiento reticular residual mínimo",
                                        "probability": 0.284,
                                        "severity": "Leve",
                                        "anatomical_zone": "Base pulmonar derecha",
                                    },
                                ],
                                "roi_hotspot": {"x": 0.33, "y": 0.64, "peak_activation": 0.28},
                                "clinical_recommendation": "Favorable evolución radiológica respecto al Día 1 (reducción >75% de la densidad alveolar). Continuar rehabilitación respiratoria.",
                            },
                            ensure_ascii=False,
                        ),
                        doctor_validation_status="pending",
                        doctor_convalidation_notes=None,
                        created_at=now - timedelta(hours=2),
                    )
                )

            if pat_003_exists:
                seed_studies.append(
                    ImageStudy(
                        id="std_rx_003",
                        patient_id="pat_003",
                        consultation_id="cst_103" if cst_103_exists else None,
                        file_name="rx_torax_mariana_sepulveda_urgencia.png",
                        file_path="/media/radiographs/std_rx_003_norm.png",
                        gradcam_heatmap_path="/media/radiographs/std_rx_003_gradcam.png",
                        sha256_hash=study_hashes["std_rx_003"],
                        projection="AP",
                        ai_status="processed",
                        primary_suspected_pathology="Atelectasia laminar basal izquierda / Sospecha TEP",
                        ai_confidence=0.872,
                        ai_findings_json=json.dumps(
                            {
                                "study_id": "std_rx_003",
                                "primary_suspected_pathology": "Atelectasia laminar basal izquierda / Sospecha TEP",
                                "ai_confidence": 0.872,
                                "findings": [
                                    {
                                        "pathology": "Atelectasia subsegmentaria basal izquierda y oligoemia focal",
                                        "probability": 0.872,
                                        "severity": "Alta",
                                        "anatomical_zone": "Lóbulo inferior izquierdo",
                                    },
                                    {
                                        "pathology": "Elevación de hemidiafragma izquierdo",
                                        "probability": 0.640,
                                        "severity": "Moderada",
                                        "anatomical_zone": "Base hemitórax izquierdo",
                                    },
                                ],
                                "roi_hotspot": {"x": 0.68, "y": 0.65, "peak_activation": 0.87},
                                "clinical_recommendation": "Hallazgos indirectos compatibles con evento tromboembólico pulmonar agudo. Confirmar mediante Angio-TAC de tórax y Dímero D.",
                            },
                            ensure_ascii=False,
                        ),
                        doctor_validation_status="pending",
                        doctor_convalidation_notes=None,
                        created_at=now - timedelta(days=1),
                    )
                )

            if seed_studies:
                db.add_all(seed_studies)
                db.commit()

        # 5. Semilla de Órdenes e Incidencias de Laboratorio (solo si la BD es nueva)
        if is_brand_new_db and db.query(LabOrder).count() == 0:
            now = datetime.utcnow()
            orders = [
                LabOrder(
                    id="lab_001",
                    request_code="SOL-2026-0812",
                    patient_id="pat_001",
                    patient_name="Rosa Elena Fuentes Morales",
                    patient_clinical_id="HC-2026-0089",
                    study_name="Gasometría Arterial en Reposo",
                    test_category="Gasometría",
                    requesting_doctor="Dra. Camila Valenzuela",
                    source="MedDetect Interno",
                    request_date=now - timedelta(minutes=25),
                    priority="urgente",
                    status="recibido",
                    clinical_indications="Exacerbación EPOC tipo B. Evaluar retención de CO2 y acidosis respiratoria con O2 a 2L.",
                    status_timeline_json=json.dumps(["Solicitud creada por Dra. Valenzuela"]),
                ),
                LabOrder(
                    id="lab_002",
                    request_code="SOL-2026-0813",
                    patient_id="pat_002",
                    patient_name="Héctor Tapia Godoy",
                    patient_clinical_id="HC-2026-0120",
                    study_name="Proteína C Reactiva Ultra (PCR)",
                    test_category="Inmunología",
                    requesting_doctor="Dra. Camila Valenzuela",
                    source="MedDetect Interno",
                    request_date=now - timedelta(minutes=40),
                    priority="normal",
                    status="aceptado",
                    clinical_indications="Sospecha de sobreinfección bronquial. Control evolutivo.",
                    status_timeline_json=json.dumps(["Solicitud creada por Dra. Valenzuela", "Aceptada por Tec. M. González"]),
                ),
                LabOrder(
                    id="lab_021",
                    request_code="SOL-2026-0791",
                    patient_id="pat_001",
                    patient_name="Rosa Elena Fuentes Morales",
                    patient_clinical_id="HC-2026-0089",
                    study_name="Gasometría Arterial basal FiO2 21%",
                    test_category="Gasometría",
                    requesting_doctor="Dra. Camila Valenzuela",
                    source="MedDetect Interno",
                    request_date=now - timedelta(hours=10),
                    sample_date=now - timedelta(hours=3),
                    processed_date=now - timedelta(hours=1),
                    priority="urgente",
                    status="pendienteValidacion",
                    clinical_indications="Control post broncodilatador.",
                    registered_by="Tec. Manuel González",
                    parameters_json=json.dumps([
                        {"id": "p1", "name": "pH", "value": "7.36", "unit": "pH", "referenceRange": "7.35 - 7.45", "isNumeric": True, "isOutOfRange": False, "observation": ""},
                        {"id": "p2", "name": "PaO2", "value": "64.5", "unit": "mmHg", "referenceRange": "80.0 - 100.0", "isNumeric": True, "isOutOfRange": True, "observation": "Insuficiencia resp. global"},
                        {"id": "p3", "name": "PaCO2", "value": "52.1", "unit": "mmHg", "referenceRange": "35.0 - 45.0", "isNumeric": True, "isOutOfRange": True, "observation": "Hipercapnia crónica"},
                    ]),
                    checklist_json=json.dumps({
                        "isPatientMatchVerified": True,
                        "isRequiredParamsComplete": True,
                        "areValuesAndUnitsCoherent": True,
                        "isRefRangeAccurate": True,
                        "isAttachedDocMatched": True,
                        "isFormatValid": True,
                        "areTechnicalNotesIncluded": False,
                    }),
                    status_timeline_json=json.dumps(["Procesado", "Enviado a revisión de calidad"]),
                ),
                LabOrder(
                    id="lab_004",
                    request_code="SOL-2026-0755",
                    patient_id="pat_004",
                    patient_name="Carlos Morales Vega",
                    patient_clinical_id="HC-2026-0160",
                    study_name="Espirometría Basal + Post-Broncodilatador e IgE Total",
                    test_category="Función Pulmonar",
                    requesting_doctor="Dra. Camila Valenzuela",
                    source="MedDetect Interno",
                    request_date=now - timedelta(days=3),
                    sample_date=now - timedelta(days=3),
                    processed_date=now - timedelta(days=3),
                    validated_at=now - timedelta(days=3),
                    validated_by="Tec. Manuel González",
                    registered_by="Tec. Manuel González",
                    priority="normal",
                    status="validado",
                    clinical_indications="Control funcional post exacerbación asmática alérgica.",
                    parameters_json=json.dumps([
                        {"id": "p1", "name": "VEF1 Post-BD", "value": "88", "unit": "% pred", "referenceRange": ">= 80", "isNumeric": True, "isOutOfRange": False, "observation": "Respuesta broncodilatadora positiva (+14%)"},
                        {"id": "p2", "name": "Relación VEF1/CVF", "value": "79.5", "unit": "%", "referenceRange": "75.0 - 85.0", "isNumeric": True, "isOutOfRange": False, "observation": "Normalizado"},
                        {"id": "p3", "name": "IgE Sérico Total", "value": "195", "unit": "UI/mL", "referenceRange": "0 - 100", "isNumeric": True, "isOutOfRange": True, "observation": "Fenotipo alérgico T2"},
                    ]),
                    status_timeline_json=json.dumps(["Solicitud creada", "Muestra procesada", "Validado y firmado"]),
                ),
            ]
            db.add_all(orders)
            db.commit()

        if is_brand_new_db and db.query(LabIncident).count() == 0:
            now = datetime.utcnow()
            incidents = [
                LabIncident(
                    id="INC-2026-001",
                    study_code="SOL-2026-0819",
                    title="Muestra hemolizada en tubo heparinizado",
                    description="Tubo de gasometría arterial presenta hemólisis grado 3 que altera medición de potasio y pO2. Se requiere nueva toma.",
                    created_at=now - timedelta(hours=3),
                    created_by="Tec. Manuel González",
                    assigned_to="Enfermería Piso 3 / Dra. Valenzuela",
                    status="Abierta",
                ),
            ]
            db.add_all(incidents)
            db.commit()

        # 6. Semilla de Bitácora de Síntomas del Portal del Paciente (pat_004 y pat_001)
        if db.query(PatientSymptomLog).count() == 0:
            now = datetime.utcnow()
            pat_004_exists = db.query(Patient).filter(Patient.id == "pat_004").first() is not None
            pat_001_exists = db.query(Patient).filter(Patient.id == "pat_001").first() is not None
            symptom_logs = []

            if pat_004_exists:
                symptom_logs.extend([
                    PatientSymptomLog(
                        id="sym_pat004_01",
                        patient_id="pat_004",
                        logged_at=now - timedelta(days=5),
                        dyspnea_mmrc=2,
                        intensity_score=6,
                        cough_level="Moderada",
                        fever_present=False,
                        perceived_evolution="Empeoramiento",
                        notes="Opresión torácica nocturna tras exposición a polvo ambiental y polen.",
                        source="manual",
                    ),
                    PatientSymptomLog(
                        id="sym_pat004_02",
                        patient_id="pat_004",
                        logged_at=now - timedelta(days=3),
                        dyspnea_mmrc=1,
                        intensity_score=4,
                        cough_level="Leve",
                        fever_present=False,
                        perceived_evolution="Mejoría",
                        notes="Mejor respuesta tras ajuste de Budesonida/Formoterol cada 12h indicado en consulta.",
                        source="pulmi_ia",
                    ),
                    PatientSymptomLog(
                        id="sym_pat004_03",
                        patient_id="pat_004",
                        logged_at=now - timedelta(days=1),
                        dyspnea_mmrc=0,
                        intensity_score=2,
                        cough_level="Leve",
                        fever_present=False,
                        perceived_evolution="Mejoría",
                        notes="Sin sibilancias al despertar. Tolerando caminata rápida sin requerir rescate.",
                        source="manual",
                    ),
                ])

            if pat_001_exists:
                symptom_logs.extend([
                    PatientSymptomLog(
                        id="sym_pat001_01",
                        patient_id="pat_001",
                        logged_at=now - timedelta(days=10),
                        dyspnea_mmrc=3,
                        intensity_score=8,
                        cough_level="Severa",
                        fever_present=True,
                        perceived_evolution="Empeoramiento",
                        notes="Fiebre de 38.2°C, expectoración mucopurulenta y fatiga al caminar pocos metros.",
                        source="manual",
                    ),
                    PatientSymptomLog(
                        id="sym_pat001_02",
                        patient_id="pat_001",
                        logged_at=now - timedelta(days=4),
                        dyspnea_mmrc=2,
                        intensity_score=5,
                        cough_level="Moderada",
                        fever_present=False,
                        perceived_evolution="Mejoría",
                        notes="Afebril tras 7 días de esquema antibiótico. Menor volumen de expectoración.",
                        source="pulmi_ia",
                    ),
                    PatientSymptomLog(
                        id="sym_pat001_03",
                        patient_id="pat_001",
                        logged_at=now - timedelta(hours=6),
                        dyspnea_mmrc=1,
                        intensity_score=3,
                        cough_level="Leve",
                        fever_present=False,
                        perceived_evolution="Mejoría",
                        notes="Control del Día 14: respiración más fluida y saturación estable en domicilio.",
                        source="manual",
                    ),
                ])

            if symptom_logs:
                db.add_all(symptom_logs)
                db.commit()

        # 7. Semilla de Documentos del Portal del Paciente (pat_004 y pat_001) con PDFs reales en disco
        if db.query(PatientDocument).count() == 0:
            now = datetime.utcnow()
            docs_dir = os.path.join(".", "storage", "documents")
            os.makedirs(docs_dir, exist_ok=True)
            pat_004_exists = db.query(Patient).filter(Patient.id == "pat_004").first() is not None
            pat_001_exists = db.query(Patient).filter(Patient.id == "pat_001").first() is not None
            portal_docs = []

            if pat_004_exists:
                espiro_disk = os.path.join(docs_dir, "espirometria_carlos_morales_2026.pdf")
                espiro_size = write_clinical_pdf_file(
                    espiro_disk,
                    title="Informe de Espirometria Basal y Post-Broncodilatador",
                    patient_name="Carlos Morales Vega (HC-2026-0160)",
                    summary_lines=[
                        "Estudio: Espirometria computarizada con curva flujo-volumen.",
                        "VEF1 Basal: 76% del teorico | VEF1 Post-Salbutamol: 88% (+14% / +340 mL).",
                        "Relacion VEF1/CVF post-BD: 79.5%.",
                        "Conclusion: Patron obstructivo leve totalmente reversible post-broncodilatador.",
                        "Firmado por: Dra. Camila Valenzuela / Lab Funcion Pulmonar MedDetect.",
                    ],
                )
                plan_disk = os.path.join(docs_dir, "plan_accion_asma_carlos_morales.pdf")
                plan_size = write_clinical_pdf_file(
                    plan_disk,
                    title="Plan Escrito de Control de Asma e Inhaloterapia",
                    patient_name="Carlos Morales Vega (HC-2026-0160)",
                    summary_lines=[
                        "1. Tratamiento controlador: Budesonida/Formoterol 160/4.5 mcg 2 puff cada 12 horas.",
                        "2. Rescate SOS: Salbutamol 100 mcg 2 puff con aerocamara ante opresion o sibilancias.",
                        "3. Control ambiental: Evitar exposicion a polvo domestico y cambios bruscos de temperatura.",
                        "4. Signos de alarma: Acudir a urgencia si PEF < 60% o disnea de reposo.",
                    ],
                )
                portal_docs.extend([
                    PatientDocument(
                        id="doc_pat004_01",
                        patient_id="pat_004",
                        title="Informe de Espirometría Basal y Post-BD",
                        category="Función Pulmonar",
                        file_format="PDF",
                        file_path="/media/documents/espirometria_carlos_morales_2026.pdf",
                        size_bytes=espiro_size,
                        uploaded_at=now - timedelta(days=3),
                        uploaded_by="Dra. Camila Valenzuela",
                    ),
                    PatientDocument(
                        id="doc_pat004_02",
                        patient_id="pat_004",
                        title="Plan Escrito de Acción en Asma e Inhaloterapia",
                        category="Indicaciones Médicas",
                        file_format="PDF",
                        file_path="/media/documents/plan_accion_asma_carlos_morales.pdf",
                        size_bytes=plan_size,
                        uploaded_at=now - timedelta(days=3, hours=1),
                        uploaded_by="Dra. Camila Valenzuela",
                    ),
                ])

            if pat_001_exists:
                nac_disk = os.path.join(docs_dir, "epicrisis_control_nac_rosa_fuentes.pdf")
                nac_size = write_clinical_pdf_file(
                    nac_disk,
                    title="Informe Radiologico y Plan de Seguimiento NAC Basal Derecha",
                    patient_name="Rosa Elena Fuentes Morales (HC-2026-0089)",
                    summary_lines=[
                        "Diagnostico: Neumonia Adquirida en la Comunidad basal derecha en paciente con EPOC.",
                        "Comparativa IA Dia 1 vs Dia 14: Aclaramiento > 75% del infiltrado alveolar basal derecho.",
                        "Esquema completado: Amoxicilina/Acido Clavulanico 875/125 mg c/12h.",
                        "Indicacion actual: Mantener broncodilatadores de larga accion y control ambulatorio.",
                    ],
                )
                portal_docs.append(
                    PatientDocument(
                        id="doc_pat001_01",
                        patient_id="pat_001",
                        title="Informe Comparativo RX Tórax Día 1 vs Día 14 (NAC)",
                        category="Imagenología",
                        file_format="PDF",
                        file_path="/media/documents/epicrisis_control_nac_rosa_fuentes.pdf",
                        size_bytes=nac_size,
                        uploaded_at=now - timedelta(hours=2),
                        uploaded_by="Dra. Camila Valenzuela",
                    )
                )

            if portal_docs:
                db.add_all(portal_docs)
                db.commit()

        # Semilla idempotente para las nuevas tablas de Citas y Notificaciones (compartidas Web + Móvil)
        now_seed = datetime.utcnow()
        if db.query(ImageStudy).filter(ImageStudy.patient_id == "pat_004").count() == 0:
            pat4_rx = db.query(Patient).filter(Patient.id == "pat_004").first()
            if pat4_rx:
                db.add(
                    ImageStudy(
                        id="std_rx_004",
                        patient_id="pat_004",
                        file_name="rx_torax_pa_carlos_morales.png",
                        file_path="/media/radiographs/std_rx_002_norm.png",
                        gradcam_heatmap_path="/media/radiographs/std_rx_002_gradcam.png",
                        sha256_hash=study_hashes.get("std_rx_002", "sha256_carlos_rx_2026"),
                        projection="PA",
                        ai_status="processed",
                        primary_suspected_pathology="Engrosamiento peribronquial leve compatible con Asma controlada",
                        ai_confidence=0.884,
                        doctor_validation_status="validated",
                        doctor_convalidation_notes="Campos pulmonares bien expandidos sin consolidaciones ni derrame. Engrosamiento peribronquial leve acorde a antecedente de asma bronquial compensada.",
                        validated_by_doctor_id="usr_doc_001",
                        validated_at=now_seed - timedelta(days=2),
                        created_at=now_seed - timedelta(days=3),
                    )
                )
                db.commit()

        if db.query(Appointment).count() == 0:
            pat4 = db.query(Patient).filter(Patient.id == "pat_004").first()
            pat1 = db.query(Patient).filter(Patient.id == "pat_001").first()
            pat3 = db.query(Patient).filter(Patient.id == "pat_003").first()
            seed_appts = []
            if pat4:
                seed_appts.extend([
                    Appointment(
                        id="apt_seed_001",
                        patient_id="pat_004",
                        patient_name=f"{pat4.first_name} {pat4.last_name}".strip(),
                        doctor_id="usr_doc_001",
                        doctor_name="Dra. Camila Valenzuela",
                        specialty="Neumología y Control de Asma",
                        institution="Hospital Clínico Central • Policlínico de Tórax",
                        scheduled_at=now_seed + timedelta(days=3, hours=2),
                        reason="Control evolutivo de asma bronquial y revisión de espirometría",
                        modality="Presencial",
                        status="confirmed",
                        notes="Traer inhalador Budesonida/Formoterol y aerocámara para revisión técnica.",
                        created_by_role="doctor",
                        channel="seed",
                    ),
                    Appointment(
                        id="apt_seed_002",
                        patient_id="pat_004",
                        patient_name=f"{pat4.first_name} {pat4.last_name}".strip(),
                        doctor_id="usr_doc_001",
                        doctor_name="Dra. Camila Valenzuela",
                        specialty="Laboratorio de Función Pulmonar",
                        institution="Hospital Clínico Central • Piso 2",
                        scheduled_at=now_seed + timedelta(days=14),
                        reason="Flujometría de seguimiento trimestral",
                        modality="Presencial",
                        status="scheduled",
                        created_by_role="doctor",
                        channel="seed",
                    ),
                ])
            if pat1:
                seed_appts.append(
                    Appointment(
                        id="apt_seed_003",
                        patient_id="pat_001",
                        patient_name=f"{pat1.first_name} {pat1.last_name}".strip(),
                        doctor_id="usr_doc_001",
                        doctor_name="Dra. Camila Valenzuela",
                        specialty="Neumología — Control Post-NAC y EPOC",
                        institution="Hospital Clínico Central • Policlínico de Tórax",
                        scheduled_at=now_seed + timedelta(days=1, hours=3),
                        reason="Evaluación de radiografía de control Día 14 y ajuste broncodilatador",
                        modality="Presencial",
                        status="confirmed",
                        created_by_role="doctor",
                        channel="seed",
                    )
                )
            if pat3:
                seed_appts.append(
                    Appointment(
                        id="apt_seed_004",
                        patient_id="pat_003",
                        patient_name=f"{pat3.first_name} {pat3.last_name}".strip(),
                        doctor_id="usr_doc_001",
                        doctor_name="Dra. Camila Valenzuela",
                        specialty="Neumología Crítica / Anticoagulación",
                        institution="Hospital Clínico Central • Unidad Respiratoria",
                        scheduled_at=now_seed + timedelta(days=2, hours=1),
                        reason="Control de evolución post-TEP y revisión de Dímero D",
                        modality="Presencial",
                        status="confirmed",
                        created_by_role="doctor",
                        channel="seed",
                    )
                )
            if seed_appts:
                db.add_all(seed_appts)
                db.commit()

        if db.query(AppNotification).count() == 0:
            seed_notifs = [
                AppNotification(
                    id="ntf_pat_001",
                    recipient_role="patient",
                    patient_id="pat_004",
                    title="Nuevo informe médico disponible",
                    message="La Dra. Camila Valenzuela publicó el resultado de tu Radiografía de Tórax y Espirometría.",
                    category="report",
                    target_route="/patient/studies",
                    is_read=False,
                    created_at=now_seed - timedelta(hours=3),
                ),
                AppNotification(
                    id="ntf_pat_002",
                    recipient_role="patient",
                    patient_id="pat_004",
                    title="Recordatorio de próxima cita médica",
                    message="Tienes control presencial de Neumología en 3 días en el Policlínico de Tórax.",
                    category="appointment",
                    target_route="/patient/appointments",
                    is_read=False,
                    created_at=now_seed - timedelta(hours=8),
                ),
                AppNotification(
                    id="ntf_doc_001",
                    recipient_role="doctor",
                    patient_id="pat_001",
                    title="Estudio radiológico pendiente de convalidación",
                    message="Rosa Elena Fuentes cuenta con análisis IA Grad-CAM listo para firma facultativa.",
                    category="alert",
                    target_route="/ai-analysis",
                    is_read=False,
                    created_at=now_seed - timedelta(hours=2),
                ),
                AppNotification(
                    id="ntf_doc_002",
                    recipient_role="doctor",
                    patient_id="pat_003",
                    title="Alerta clínica prioritaria",
                    message="Mariana Sepúlveda permanece en vigilancia estrecha respiratoria (SatO2 < 91%).",
                    category="alert",
                    target_route="/patients/pat_003",
                    is_read=False,
                    created_at=now_seed - timedelta(hours=5),
                ),
            ]
            db.add_all(seed_notifs)
            db.commit()

        logger.info("Datos semilla de MedDetect verificados en PostgreSQL.")
    except Exception as exc:
        db.rollback()
        logger.warning(f"No se pudieron inicializar los datos semilla: {exc}")
